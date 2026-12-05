#!/usr/bin/env bash
# 回滚：用某份 mysqldump 覆盖现有库。导入前一定先备份当前现场，所以回滚本身也可回滚。
# 用法： ./rollback.sh --list
#         ./rollback.sh --dry-run [--from FILE]
#         ./rollback.sh [--from FILE] [--yes]
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_common.sh
source "$SCRIPT_DIR/_common.sh"

MODE="run"; FROM=""; AUTO_YES=0
while [ $# -gt 0 ]; do
    case "$1" in
        --list)    MODE="list"; shift ;;
        --dry-run) MODE="dry"; shift ;;
        --from)    FROM="${2:?--from 需要备份文件路径}"; shift 2 ;;
        --yes)     AUTO_YES=1; shift ;;
        -h|--help) sed -n '2,7p' "$0"; exit 0 ;;
        *)         die "无法识别的参数：$1" "可用参数：--list --dry-run --from --yes" ;;
    esac
done

[ -d "$BACKUP_DIR" ] || die "备份目录不存在：$BACKUP_DIR" "先跑 ./backup.sh 生成第一份备份"
mapfile -t dumps < <(ls -1t "$BACKUP_DIR"/*.sql 2>/dev/null || true)
[ "${#dumps[@]}" -gt 0 ] || die "备份目录里没有 .sql 文件" "先跑 ./backup.sh"

if [ "$MODE" = "list" ]; then
    echo "可用备份（最新在前）："
    i=0
    for f in "${dumps[@]}"; do
        i=$((i + 1))
        printf '  [%d] %s  %s KB  %s\n' "$i" "$(date -r "$f" '+%Y-%m-%d %H:%M:%S')" "$(( $(wc -c < "$f") / 1024 ))" "$(basename "$f")"
    done
    echo
    echo "回滚第 1 份：./rollback.sh --from \"${dumps[0]}\""
    echo "只看计划：  ./rollback.sh --dry-run --from \"${dumps[0]}\""
    exit 0
fi

target="$FROM"
if [ -z "$target" ]; then
    target="${dumps[0]}"
    warn "未指定 --from，默认取最新一份：$target"
fi
[ -f "$target" ] || die "找不到备份文件：$target" "用 ./rollback.sh --list 看可用清单"

grep -q "CREATE TABLE" "$target" || die "备份里没有 CREATE TABLE，不像完整的 mysqldump，拒绝导入" "确认这是 mysqldump 原始输出，不要手工裁剪"
ncreate="$(grep -c "CREATE TABLE" "$target" || true)"
ninsert="$(grep -c "INSERT INTO" "$target" || true)"
ok "备份校验通过：CREATE TABLE $ncreate 处，INSERT INTO $ninsert 处"

docker inspect bb-db >/dev/null 2>&1 || die "找不到 bb-db 容器" "docker compose -f $SCRIPT_DIR/docker-compose.yml ps"

before="$(db_count dish)"; beforeo="$(db_count orders)"
info "回滚前现场：菜品 $before，订单 $beforeo"

if [ "$MODE" = "dry" ]; then
    echo
    info "试运行：不导入。计划依次执行——"
    info "  1) mysqldump 备份当前库到 $BACKUP_DIR/pre-rollback-<时间戳>-blind_box_meal.sql"
    info "  2) mysql 导入 $target"
    info "  3) 复核 dish / orders 行数并打印"
    info "第 1 步失败会直接中止，不会执行第 2 步。"
    exit 0
fi

if [ "$AUTO_YES" != "1" ]; then
    echo
    warn "即将用 $(basename "$target") 覆盖库 blind_box_meal：备份里存在的表会被删除重建。"
    printf '确认无误请输入 yes（其它任意输入取消）：'
    read -r ans
    [ "$ans" = "yes" ] || { info "已取消，未做任何改动。"; exit 0; }
fi

# 先备份当前现场（失败即中止）
ts="$(date +%Y%m%d-%H%M%S)"
pre="$BACKUP_DIR/pre-rollback-${ts}-blind_box_meal.sql"
docker exec bb-db sh -c 'mysqldump --single-transaction --routines --events --default-character-set=utf8mb4 -uroot -p"$MYSQL_ROOT_PASSWORD" blind_box_meal' > "$pre" 2>>"$LOG_DIR/deploy.log"
pre_sz=$(wc -c < "$pre" | tr -d ' ')
if [ "${pre_sz:-0}" -lt 200 ]; then
    rm -f "$pre"
    die "回滚前的现场备份失败，已中止（不允许无备份覆盖数据）" "先 ./backup.sh 排查 mysqldump 是否可用"
fi
ok "已备份当前现场：$pre（$((pre_sz / 1024)) KB）"

info "导入 $target ..."
if ! docker exec -i bb-db sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" --default-character-set=utf8mb4 blind_box_meal' < "$target" 2>>"$LOG_DIR/deploy.log"; then
    die "导入失败，可能处于半导入状态" "用刚才那份现场备份退回：./rollback.sh --from \"$pre\" --yes"
fi

after="$(db_count dish)"; aftero="$(db_count orders)"; afteru="$(db_count user)"
echo
ok "导入完成，核对："
printf '  菜品 dish   回滚前 %s -> 现在 %s\n' "$before" "$after"
printf '  订单 orders 回滚前 %s -> 现在 %s\n' "$beforeo" "$aftero"
printf '  账号 user   现在 %s\n' "$afteru"
info "回滚前现场留档：$pre"
if curl -s -m 5 -o /dev/null -X POST "http://127.0.0.1:$(env_get APP_PORT)/api/auth/login" -H 'Content-Type: application/json' -d "{\"username\":\"test\",\"password\":\"$(demo_password)\"}" 2>/dev/null; then
    ok "后端接口仍可访问（数据即时生效，不需要重启容器）"
else
    warn "后端接口没响应，检查 docker logs bb-app"
fi
