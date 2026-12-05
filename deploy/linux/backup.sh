#!/usr/bin/env bash
# 备份：mysqldump（容器内）+ 上传目录 tar + .env 副本。只新增文件，最多按数量轮转旧备份。
# 用法： ./backup.sh [标签]        例：./backup.sh pre-upgrade
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_common.sh
source "$SCRIPT_DIR/_common.sh"

TAG="${1:-manual}"
TAG="$(printf '%s' "$TAG" | tr -c 'A-Za-z0-9_.-' '-')"

docker inspect bb-db >/dev/null 2>&1 || die "找不到 bb-db 容器" "先 ./install.sh，或 docker compose -f $SCRIPT_DIR/docker-compose.yml ps 看状态"

mkdir -p "$BACKUP_DIR" "$BACKUP_ROOT/uploads"
ts="$(date +%Y%m%d-%H%M%S)"
dbfile="$BACKUP_DIR/${TAG}-${ts}-blind_box_meal.sql"

info "导出数据库到 $dbfile"
docker exec bb-db sh -c 'mysqldump --single-transaction --routines --events --default-character-set=utf8mb4 -uroot -p"$MYSQL_ROOT_PASSWORD" blind_box_meal' > "$dbfile" 2>>"$LOG_DIR/deploy.log" || die "mysqldump 失败，已中止（不会做任何破坏性操作）" "看 $LOG_DIR/deploy.log；确认容器在跑：docker ps"

sz=$(wc -c < "$dbfile" | tr -d ' ')
[ "$sz" -ge 200 ] || die "备份只有 $sz 字节，判定无效并已删除该文件" "检查库是否真的存在数据：docker exec bb-db mysql -uroot -p\"\$MYSQL_ROOT_PASSWORD\" -e 'show tables' blind_box_meal"
rm -f "$dbfile.tmp" 2>/dev/null || true
ok "数据库备份完成：$dbfile（$((sz / 1024)) KB）"

# 上传目录（图片）
if [ -d "$BASE_DIR/server/uploads" ]; then
    tarfile="$BACKUP_ROOT/uploads/uploads-${ts}.tar.gz"
    mkdir -p "$BACKUP_ROOT/uploads"
    tar czf "$tarfile" -C "$BASE_DIR/server" uploads 2>/dev/null && ok "上传目录备份：$tarfile" || warn "上传目录打包失败（不影响数据库备份）"
fi

# .env 副本（含口令，权限收紧）
if [ -f "$ENV_FILE" ]; then
    cp -f "$ENV_FILE" "$BACKUP_ROOT/env-${ts}.txt"
    chmod 600 "$BACKUP_ROOT/env-${ts}.txt"
    ok "口令文件副本：$BACKUP_ROOT/env-${ts}.txt（600）"
fi

echo "$dbfile" > "$BACKUP_ROOT/LATEST.txt"
printf '%s\t%s\t%s\t%s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$TAG" "$dbfile" "$sz" >> "$BACKUP_ROOT/backup-index.txt"

# 轮转：只删备份目录里的 .sql，且必须通过路径守卫
mapfile -t all < <(ls -1t "$BACKUP_DIR"/*.sql 2>/dev/null || true)
if [ "${#all[@]}" -gt "$KEEP_BACKUPS" ]; then
    for victim in "${all[@]:$KEEP_BACKUPS}"; do
        rm_rf_under "$victim" "备份轮转，只保留最近 $KEEP_BACKUPS 份" || true
    done
    info "已轮转旧备份，当前保留 ${#all[@]} -> $KEEP_BACKUPS 份"
fi

ok "备份完成。回滚方法：./rollback.sh --list 看清单，./rollback.sh --from \"$dbfile\" 恢复"
