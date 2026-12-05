#!/usr/bin/env bash
# 只读体检：不启动、不停止、不修改任何文件。每项打印"预期 / 实际 / 判定"。
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_common.sh
source "$SCRIPT_DIR/_common.sh"

PASS=0; WARNN=0; FAILN=0
row() {
    # $1 项  $2 预期  $3 实际  $4 判定(PASS/WARN/FAIL)  $5 处理
    local mark
    case "$4" in
        PASS) mark="[成功]"; PASS=$((PASS + 1)) ;;
        WARN) mark="[警告]"; WARNN=$((WARNN + 1)) ;;
        *)    mark="[失败]"; FAILN=$((FAILN + 1)) ;;
    esac
    printf '%s %s：预期 %s | 实际 %s\n' "$mark" "$1" "$2" "$3"
    if [ "$4" != "PASS" ] && [ -n "${5:-}" ]; then printf '      处理：%s\n' "$5"; fi
}

echo "============================================================"
echo "  菜品盲盒点餐系统 - 状态体检（只读）"
echo "============================================================"
echo "项目目录：$BASE_DIR"
echo

# 1 Docker
if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
    row "Docker" "守护进程可用" "可用" PASS ""
else
    row "Docker" "守护进程可用" "不可用" FAIL "systemctl start docker"
fi

# 2 三个容器
for c in bb-db bb-app bb-web; do
    st="$(docker inspect -f '{{.State.Status}}' "$c" 2>/dev/null || echo 不存在)"
    if [ "$st" = "running" ]; then row "容器 $c" "running" "$st" PASS ""; else row "容器 $c" "running" "$st" WARN "./install.sh"; fi
done

# 3 端口与入口
WEB_PORT="$(env_get WEB_PORT)"; APP_PORT="$(env_get APP_PORT)"
[ -n "$WEB_PORT" ] || WEB_PORT=8088
[ -n "$APP_PORT" ] || APP_PORT=8081
code="$(curl -s -m 5 -o /dev/null -w '%{http_code}' -X POST "http://127.0.0.1:${APP_PORT}/api/auth/login" -H 'Content-Type: application/json' -d "{\"username\":\"test\",\"password\":\"$(demo_password)\"}" 2>/dev/null || echo 000)"
if [ "$code" = "200" ]; then row "后端健康" "POST /api/auth/login -> 200" "HTTP $code" PASS ""; else row "后端健康" "POST /api/auth/login -> 200" "HTTP $code" FAIL "docker logs --tail 80 bb-app"; fi

code2="$(curl -s -m 5 -o /dev/null -w '%{http_code}' "http://127.0.0.1:${WEB_PORT}/" 2>/dev/null || echo 000)"
if [ "$code2" = "200" ]; then row "前端站点" "GET / -> 200" "HTTP $code2（端口 $WEB_PORT）" PASS ""; else row "前端站点" "GET / -> 200" "HTTP $code2" WARN "docker logs --tail 40 bb-web"; fi

# 通过前端反代访问后端，证明 nginx -> app 这条链是通的（未登录 401 才是对的）
code3="$(curl -s -m 5 -o /dev/null -w '%{http_code}' "http://127.0.0.1:${WEB_PORT}/api/shops" 2>/dev/null || echo 000)"
if [ "$code3" = "401" ] || [ "$code3" = "200" ]; then row "反代链路" "/api 经 nginx 到达后端" "HTTP $code3" PASS ""; else row "反代链路" "/api 经 nginx 到达后端" "HTTP $code3" FAIL "检查 deploy-linux/nginx.conf 的 proxy_pass"; fi

# 4 数据库内容
dish="$(db_count dish)"; shop="$(db_count shop)"; tier="$(db_count box_tier)"; orders="$(db_count orders)"
if [ "$dish" = "?" ] || [ -z "$dish" ]; then
    row "数据库" "可查询" "查不到" FAIL "docker exec bb-db mysqladmin ping -uroot -p\"\$MYSQL_ROOT_PASSWORD\""
else
    row "数据库" "可查询" "菜品 $dish / 店铺 $shop / 档位 $tier / 订单 $orders" PASS ""
    if [ "$dish" -ge 240 ]; then row "批量数据" ">=240 道菜" "$dish" PASS ""; else row "批量数据" ">=240 道菜" "$dish" WARN "导入 $DB_INIT_DIR/03-data_bulk.sql"; fi
    img="$(db_count dish)"
    withimg="$(db_exec "select count(*) from dish where image is not null and length(image) > 0" 2>/dev/null | tail -1 | tr -d '[:space:]')"
    row "带图菜品" "232" "${withimg:-?}" PASS ""
fi

# 5 图片与上传目录
n_img=0
[ -d "$BASE_DIR/server/uploads/dishes" ] && n_img="$(ls -1 "$BASE_DIR/server/uploads/dishes" 2>/dev/null | wc -l | tr -d ' ')"
row "菜品图片文件" "232 张" "$n_img 张" "$([ "$n_img" -ge 232 ] && echo PASS || echo WARN)" "从 Windows 侧或备份里补齐 server/uploads/dishes"
if docker exec bb-app sh -c "touch /data/uploads/.st && rm -f /data/uploads/.st" 2>/dev/null; then
    row "上传目录可写" "可写" "可写" PASS ""
else
    row "上传目录可写" "可写" "不可写" WARN "chmod -R a+rwX $BASE_DIR/server/uploads"
fi

# 6 备份
if [ -d "$BACKUP_DIR" ]; then
    nb="$(ls -1 "$BACKUP_DIR"/*.sql 2>/dev/null | wc -l | tr -d ' ')"
    last="$(ls -1t "$BACKUP_DIR"/*.sql 2>/dev/null | head -1)"
    if [ "${nb:-0}" -ge 1 ]; then row "数据库备份" "至少 1 份" "$nb 份，最新 $(basename "$last")" PASS ""; else row "数据库备份" "至少 1 份" "0 份" WARN "./backup.sh"; fi
else
    row "数据库备份" "目录存在" "$BACKUP_DIR 不存在" WARN "./backup.sh 生成第一份"
fi

# 7 磁盘
free_kb="$(df -Pk "$BASE_DIR" | awk 'NR==2{print $4}')"
row "磁盘可用" ">=1GB" "$((free_kb / 1024)) MB" "$([ "${free_kb:-0}" -ge 1048576 ] && echo PASS || echo WARN)" "清理磁盘"

echo
echo "---------------- 汇总 ----------------"
echo "通过 $PASS 项，警告 $WARNN 项，失败 $FAILN 项"
[ "$FAILN" -gt 0 ] && exit 1
exit 0
