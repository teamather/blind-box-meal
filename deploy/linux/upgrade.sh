#!/usr/bin/env bash
# 升级：用新包覆盖运行文件与镜像，健康检查不过就自动退回旧版本。
# 用法： ./upgrade.sh --package blind-box-meal-1.0.1.tar.gz [--force]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_common.sh
source "$SCRIPT_DIR/_common.sh"

PKG=""; FORCE=0
while [ $# -gt 0 ]; do
    case "$1" in
        --package) PKG="${2:?--package 需要 tar.gz 路径}"; shift 2 ;;
        --force)   FORCE=1; shift ;;
        -h|--help) sed -n '2,3p' "$0"; exit 0 ;;
        *)         die "无法识别的参数：$1" "可用参数：--package --force" ;;
    esac
done

[ -n "$PKG" ] || die "必须指定 --package" "./upgrade.sh --package /root/blind-box-meal-1.0.1.tar.gz"
[ -f "$PKG" ] || die "升级包不存在：$PKG" "确认已上传，并核对 SHA256SUMS.txt"
require_docker
compose ps >/dev/null 2>&1 || die "当前没有已安装的实例" "首次部署请用 ./install.sh，不要用 upgrade.sh"

CUR_VER_RAW="$(cat "$BASE_DIR/VERSION" 2>/dev/null | tr -d '[:space:]')"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/bb-upgrade.XXXXXX")" || die "无法创建临时目录" "检查 /tmp 是否可写"
# 只在临时目录内清理，且必须通过守卫
trap '[ -n "${tmp:-}" ] && rm_rf_under "$tmp" "升级临时目录清理" >/dev/null 2>&1 || true' EXIT

info "步骤 1/5 解包与版本核对"
tar xzf "$PKG" -C "$tmp" || die "解包失败" "确认 tar.gz 完整：tar tzf $PKG | head"
inner="$(find "$tmp" -mindepth 1 -maxdepth 1 -type d | head -1)"
[ -n "$inner" ] || die "升级包结构不对，找不到 blind-box-meal-<版本> 目录" "用 build_package.sh 重新打包"
tmp_phys="$(readlink -f "$tmp")"
inner_phys="$(readlink -f "$inner")"
case "$inner_phys" in
    "$tmp_phys"/*) ;;
    *) rm_rf_under "$tmp" "升级临时目录（解包内容越界）" || true; die "升级包解出来的目录 $inner_phys 不在临时目录 $tmp_phys 之内，疑似构造过的包" "只用 build_package.sh 产出的原始包" ;;
esac
NEW_VER="$(assert_version "$(cat "$inner/VERSION" 2>/dev/null | tr -d '[:space:]')" "升级包内 VERSION")"
[ "$NEW_VER" = "$CUR_VER" ] && [ "$FORCE" != "1" ] && die "当前已是 $NEW_VER；如需重装请加 --force" "./upgrade.sh --package \"$PKG\" --force"
ok "版本 $CUR_VER -> $NEW_VER"

info "步骤 2/5 升级前备份"
"$SCRIPT_DIR/backup.sh" "pre-upgrade-$CUR_VER-to-$NEW_VER" >/dev/null || die "升级前备份失败，已中止（不覆盖任何东西）" "先跑 ./backup.sh 排查 mysqldump"
ok "已备份当前数据库与上传目录"

info "步骤 3/5 备份旧运行文件"
CUR_VER="$(assert_version "$CUR_VER_RAW" "$BASE_DIR/VERSION")"
prev="$(mkdir_under "$BASE_DIR/.previous/$CUR_VER-$(date +%Y%m%d-%H%M%S)" "旧版本留档目录")"
for f in $JAR_GLOB; do [ -f "$f" ] && cp -f "$f" "$prev/" && break; done
[ -d "$BASE_DIR/web/dist" ] && cp -rL "$BASE_DIR/web/dist" "$prev/dist"
cp -f "$BASE_DIR/VERSION" "$prev/" 2>/dev/null || true
ok "旧 jar 与 dist 已留档：$prev"

info "步骤 4/5 覆盖并加载镜像"
cp -f "$inner/server/target/"*.jar "$BASE_DIR/server/target/" 2>/dev/null || die "新 jar 缺失" "重新打包"
rm_rf_under "$BASE_DIR/web/dist" "替换前端产物" && cp -r "$inner/web/dist" "$BASE_DIR/web/dist"
cp -f "$inner/VERSION" "$BASE_DIR/VERSION"
for f in docker-compose.yml nginx.conf install.sh status.sh backup.sh rollback.sh upgrade.sh build_package.sh _common.sh; do
    [ -f "$inner/deploy-linux/$f" ] && cp -f "$inner/deploy-linux/$f" "$SCRIPT_DIR/$f"
done
chmod +x "$SCRIPT_DIR"/*.sh
if [ -f "$inner/images.tar" ]; then
    docker load -i "$inner/images.tar" >/dev/null || die "镜像加载失败" "docker load -i $inner/images.tar 手动看报错"
    ok "镜像已加载"
else
    compose build app || die "镜像构建失败" "目标机无网时请用带 images.tar 的包"
fi
cp -f "$inner/server/src/main/resources/"*.sql "$BASE_DIR/server/src/main/resources/" 2>/dev/null || true
cp -f "$BASE_DIR/server/src/main/resources/schema.sql" "$DB_INIT_DIR/01-schema.sql" 2>/dev/null || true
cp -f "$BASE_DIR/server/src/main/resources/data.sql" "$DB_INIT_DIR/02-data.sql" 2>/dev/null || true
[ -f "$BASE_DIR/server/src/main/resources/data_bulk.sql" ] && cp -f "$BASE_DIR/server/src/main/resources/data_bulk.sql" "$DB_INIT_DIR/03-data_bulk.sql"

info "步骤 5/5 重启并健康检查"
compose up -d >/dev/null || die "容器重启失败" "docker compose -f $SCRIPT_DIR/docker-compose.yml logs --tail 60"
APP_PORT="$(env_get APP_PORT)"; [ -n "$APP_PORT" ] || APP_PORT=8081
if health_wait "http://127.0.0.1:${APP_PORT}" 60; then
    echo
    ok "升级完成：$CUR_VER -> $NEW_VER"
    print_ready
    exit 0
fi

warn "健康检查失败，开始自动退回 $CUR_VER"
rm_rf_under "$BASE_DIR/web/dist" "回滚前端产物" || true
[ -d "$prev/dist" ] && cp -r "$prev/dist" "$BASE_DIR/web/dist"
for f in "$prev"/*.jar; do [ -f "$f" ] && cp -f "$f" "$BASE_DIR/server/target/" && break; done
[ -f "$prev/VERSION" ] && cp -f "$prev/VERSION" "$BASE_DIR/VERSION"
compose up -d >/dev/null 2>&1 || true
if health_wait "http://127.0.0.1:${APP_PORT}" 40; then
    die "升级失败，已自动退回 $CUR_VER 且服务正常" "新包问题排查：docker logs bb-app；数据库备份在 $BACKUP_DIR"
else
    die "升级失败且退回后健康检查仍未通过" "手动恢复：./rollback.sh --list 选 pre-upgrade 那份；容器日志 docker logs bb-app"
fi
