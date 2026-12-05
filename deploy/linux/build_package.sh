#!/usr/bin/env bash
# 打离线部署包：镜像 docker save + 运行所需文件 + 校验值。目标机不需要联网、不需要 Maven/Node。
# 用法： ./build_package.sh [--skip-build] [--out DIR] [--keep-stage]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_common.sh
source "$SCRIPT_DIR/_common.sh"

SKIP_BUILD=0; KEEP_STAGE=0; OUT_DIR="${OUT_DIR:-$PKG_ROOT}"
while [ $# -gt 0 ]; do
    case "$1" in
        --skip-build) SKIP_BUILD=1; shift ;;
        --keep-stage) KEEP_STAGE=1; shift ;;
        --out)        OUT_DIR="${2:?--out 需要目录}"; shift 2 ;;
        --dry-run)    DRYONLY=1; shift ;;
        -h|--help)    sed -n '2,3p' "$0"; exit 0 ;;
        *)            die "无法识别的参数：$1" "可用参数：--skip-build --keep-stage --out" ;;
    esac
done

VERSION="$(assert_version "$(cat "$BASE_DIR/VERSION" 2>/dev/null | tr -d '[:space:]')" "$BASE_DIR/VERSION")"
OUT_DIR="$(mkdir_under "$OUT_DIR" "包输出目录")"
STAGE="$OUT_DIR/blind-box-meal-$VERSION"
TARBALL="$(mkfile_under "$OUT_DIR/blind-box-meal-$VERSION.tar.gz" "离线包路径")"

echo "============================================================"
echo "  菜品盲盒点餐系统 - 打离线部署包（Linux/Docker）"
echo "============================================================"
echo "版本：$VERSION    输出：$OUT_DIR"

EXIT_CODE=1
info "步骤 1/5 前置检查"
require_docker
require_file "$SCRIPT_DIR/docker-compose.yml" "确认 deploy-linux 目录完整"
require_file "$SCRIPT_DIR/install.sh" "确认 deploy-linux/install.sh 存在"
require_file "$BASE_DIR/docs/部署说明-Linux.md" "包里没有安装手册，收到包的人无法自助部署" 2>/dev/null || \
    require_file "$BASE_DIR/docs/部署说明-Linux.md" "先在 docs 目录准备 部署说明-Linux.md"

jar=""; for f in $JAR_GLOB; do [ -f "$f" ] && jar="$f" && break; done
[ -n "$jar" ] || die "没有 server/target/blind-box-meal-*.jar" "在有 Maven 的机器上：cd server && ./mvnw -DskipTests package"
[ -f "$DIST_INDEX" ] || die "没有 web/dist/index.html" "在有 Node 的机器上：cd web && npm run build"
ok "产物齐全：$(basename "$jar") + web/dist"

EXIT_CODE=4
info "步骤 2/5 构建镜像"
if [ "$SKIP_BUILD" = "1" ] && docker image inspect "blind-box-meal-app:$VERSION" >/dev/null 2>&1; then
    ok "复用已有镜像 blind-box-meal-app:$VERSION"
else
    compose build app
    ok "后端镜像构建完成"
fi
DB_IMAGE_NAME="$(env_get DB_IMAGE)"; [ -n "$DB_IMAGE_NAME" ] || DB_IMAGE_NAME="mysql:8.0-bullseye"
for need in "$DB_IMAGE_NAME" "nginx:1.26-alpine" "blind-box-meal-app:$VERSION"; do
    docker image inspect "$need" >/dev/null 2>&1 || docker pull "$need" >/dev/null || die "镜像不可用：$need" "确认网络或改用 --offline 前先手动 docker pull"
done
ok "待打包镜像：$DB_IMAGE_NAME / nginx:1.26-alpine / blind-box-meal-app:$VERSION"

info "步骤 3/5 组装暂存目录"
rm_rf_under "$STAGE" "重建暂存目录" || true
mkdir_under "$STAGE" "暂存根目录" >/dev/null
mkdir -p "$STAGE"/{deploy-linux,server/target,server/src/main/resources,server/uploads,web,cloud-deploy}

cp -f "$SCRIPT_DIR"/{docker-compose.yml,nginx.conf,install.sh,status.sh,backup.sh,rollback.sh,upgrade.sh,build_package.sh,test_guards.sh,_common.sh} "$STAGE/deploy-linux/" 2>/dev/null || \
    die "deploy-linux 脚本不完整" "确认这 10 个文件都在 $SCRIPT_DIR"
[ -f "$BASE_DIR/docs/部署说明-Linux.md" ] && cp -f "$BASE_DIR/docs/部署说明-Linux.md" "$STAGE/deploy-linux/"
cp -f "$BASE_DIR/deploy/cloud/preflight.sh" "$STAGE/cloud-deploy/" 2>/dev/null || warn "缺 deploy/cloud/preflight.sh，包内将没有只读探测脚本"
cp -f "$BASE_DIR"/{VERSION,README.md} "$STAGE/" 2>/dev/null || true
cp -f "$jar" "$STAGE/server/target/"
cp -f "$RES_DIR"/{schema.sql,data.sql} "$STAGE/server/src/main/resources/"
[ -f "$RES_DIR/data_bulk.sql" ] && cp -f "$RES_DIR/data_bulk.sql" "$STAGE/server/src/main/resources/"
if [ -f "$BASE_DIR/scripts/data/image_manifest.json" ]; then
    mkdir -p "$STAGE/scripts/data"
    cp -f "$BASE_DIR/scripts/data/image_manifest.json" "$STAGE/scripts/data/"
fi
cp -rL "$BASE_DIR/web/dist/." "$STAGE/web/dist/"
cp -rL "$BASE_DIR/server/uploads/." "$STAGE/server/uploads/"

# 行尾归一 + 可执行位：Windows 工作区里可能是 CRLF，Linux 上 bash 会报 $'\r'
normalize_lf "$STAGE/deploy-linux"
normalize_lf "$STAGE/cloud-deploy"
chmod +x "$STAGE/deploy-linux/"*.sh "$STAGE/cloud-deploy/"*.sh 2>/dev/null || true
assert_no_cr "$STAGE/deploy-linux" "包内 deploy-linux 脚本"
assert_no_cr "$STAGE/cloud-deploy" "包内 cloud-deploy 脚本"

# 口令清洗：包里绝不带 .env；application.yml 原样复制（只含环境变量占位符）
rm -f "$STAGE/deploy-linux/.env" 2>/dev/null || true
cp -f "$RES_DIR/application.yml" "$STAGE/server/src/main/resources/application.yml"

# 结构自检：容器按这些路径找文件，嵌套一层就会 404（曾经真踩过 uploads/uploads）
selfcheck_failed=0
[ -f "$STAGE/web/dist/index.html" ] || { warn "包内缺 web/dist/index.html"; selfcheck_failed=1; }
[ -f "$STAGE/server/target/blind-box-meal-$VERSION.jar" ] || { warn "包内缺 server/target/blind-box-meal-$VERSION.jar"; selfcheck_failed=1; }
[ -f "$STAGE/server/src/main/resources/schema.sql" ] || { warn "包内缺 schema.sql"; selfcheck_failed=1; }
[ -f "$STAGE/deploy-linux/install.sh" ] || { warn "包内缺 deploy-linux/install.sh"; selfcheck_failed=1; }
pkg_img="$(find "$STAGE/server/uploads/dishes" -type f 2>/dev/null | wc -l | tr -d ' ')"
src_img="$(find "$BASE_DIR/server/uploads/dishes" -type f 2>/dev/null | wc -l | tr -d ' ')"
[ "$pkg_img" = "$src_img" ] || { warn "菜品图数量不符：包内 $pkg_img / 源 $src_img"; selfcheck_failed=1; }
[ -d "$STAGE/server/uploads/uploads" ] && { warn "出现嵌套目录 server/uploads/uploads"; selfcheck_failed=1; }
[ -d "$STAGE/web/dist/dist" ] && { warn "出现嵌套目录 web/dist/dist"; selfcheck_failed=1; }
if [ "$selfcheck_failed" = "1" ]; then
    rm_rf_under "$STAGE" "结构自检失败，清理半成品" || true
    die "包结构自检未通过，已中止（未生成 tar.gz）" "对照上面的警告修正 build_package.sh 的复制路径后重跑"
fi
ok "包结构自检通过：index.html / jar / schema.sql / install.sh 就位，菜品图 $pkg_img 张与源一致，无嵌套目录"

nfiles="$(find "$STAGE" -type f | wc -l | tr -d ' ')"
ok "暂存文件 $nfiles 个"

info "步骤 4/5 凭据扫描"
if grep -rInE "(password:[[:space:]]*(CHANGE_ME)?[[:space:]]*[0-9]{6,}|api[_-]?key[[:space:]]*[:=][[:space:]]*[A-Za-z0-9_-]{12,}|BEGIN (RSA|EC) PRIVATE KEY)" "$STAGE" 2>/dev/null | grep -v CHANGE_ME | head -5 | grep -q .; then
    grep -rIlE "(api[_-]?key[[:space:]]*[:=][[:space:]]*[A-Za-z0-9_-]{12,}|BEGIN (RSA|EC) PRIVATE KEY)" "$STAGE" 2>/dev/null | head -5
    die "包内检测到疑似真实凭据，已中止（未生成 tar.gz）" "把凭据从上面这些文件里删掉再重跑"
fi
ok "凭据扫描通过：包内无硬编码口令、无密钥"

info "步骤 5/5 导出镜像与校验值"
docker save -o "$STAGE/images.tar" "$DB_IMAGE_NAME" "nginx:1.26-alpine" "blind-box-meal-app:$VERSION"
( cd "$STAGE" && find . -type f ! -name SHA256SUMS.txt -print0 | sort -z | xargs -0 sha256sum ) > "$STAGE/SHA256SUMS.txt"
tar czf "$TARBALL" -C "$OUT_DIR" "$(basename "$STAGE")"
sha="$(sha256sum "$TARBALL" | cut -d' ' -f1)"
size="$(du -h "$TARBALL" | cut -f1)"

echo
ok "离线包：$TARBALL（$size）"
echo "  SHA256：$sha"
echo "  目标机校验：sha256sum -c <(echo \"$sha  blind-box-meal-$VERSION.tar.gz\")"
echo "  目标机安装：tar xzf blind-box-meal-$VERSION.tar.gz && cd blind-box-meal-$VERSION/deploy-linux && ./install.sh --offline images.tar"

[ "$KEEP_STAGE" = "1" ] && info "暂存目录保留：$STAGE" || rm_rf_under "$STAGE" "打包完成后清理暂存目录"
exit 0
