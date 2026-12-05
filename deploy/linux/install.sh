#!/usr/bin/env bash
# 一键安装（Linux / Docker）。可重复执行：口令复用、库已初始化则不重复导入。
# 用法： ./install.sh [--port 8088] [--db-image mysql:8.0] [--offline images.tar] [--keep 3] [--dry-run]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_common.sh
source "$SCRIPT_DIR/_common.sh"

DRY=0
OFFLINE=""
NEW_PORT=""
NEW_DB_IMAGE=""

while [ $# -gt 0 ]; do
    case "$1" in
        --port)      NEW_PORT="${2:?--port 需要一个端口}"; shift 2 ;;
        --db-image)  NEW_DB_IMAGE="${2:?--db-image 需要一个镜像名}"; shift 2 ;;
        --offline)   OFFLINE="${2:?--offline 需要镜像包路径}"; shift 2 ;;
        --keep)      KEEP_BACKUPS="${2:?--keep 需要个数}"; shift 2 ;;
        --dry-run)   DRY=1; shift ;;
        -h|--help)   sed -n '2,5p' "$0"; exit 0 ;;
        *)           die "无法识别的参数：$1" "可用参数：--port --db-image --offline --keep --dry-run" ;;
    esac
done

echo "============================================================"
echo "  菜品盲盒点餐系统 - Linux/Docker 一键安装"
echo "============================================================"
echo "项目目录：$BASE_DIR"
[ "$DRY" = "1" ] && echo "模式：试运行（只检查与打印计划，不创建容器、不写文件）"

# ---------- 1 前置检查 ----------
EXIT_CODE=1
info "步骤 1/6 前置检查"
require_docker
require_file "$SCRIPT_DIR/docker-compose.yml" "确认 deploy-linux 目录完整"
require_file "$SCRIPT_DIR/nginx.conf" "确认 deploy-linux/nginx.conf 存在"
require_file "$RES_DIR/schema.sql" "确认 server/src/main/resources/schema.sql 存在"
require_cmd curl "安装 curl：yum install -y curl"

jar_found=0
for f in $JAR_GLOB; do [ -f "$f" ] && jar_found=1 && info "后端 jar：$(basename "$f")"; done
[ "$jar_found" = "1" ] || die "找不到 server/target/blind-box-meal-*.jar" "在有 Maven 的机器上执行 mvnw -DskipTests package 后把 jar 一起放进包，或用 --offline 加载已构建镜像"

[ -f "$DIST_INDEX" ] || die "找不到前端构建产物 web/dist/index.html" "在有 Node 的机器上执行：cd web && npm run build，然后把 web/dist 整个放进包"
ok "构建产物齐全（jar + dist）"

if [ ! -d "$BASE_DIR/server/uploads/dishes" ]; then
    warn "server/uploads/dishes 不存在：菜品图会全部走占位图"
fi

# ---------- 2 端口 ----------
EXIT_CODE=1
info "步骤 2/6 端口检查"
if [ ! -f "$ENV_FILE" ] && ls "$BACKUP_ROOT"/env-*.txt >/dev/null 2>&1; then
    warn "本次会生成新口令，但历史备份里有旧口令文件：$(ls -1t "$BACKUP_ROOT"/env-*.txt | head -1)"
    warn "如果数据卷里还是旧口令，请先把它复制成 $ENV_FILE 再安装，否则数据库会连不上。"
fi
ensure_env
[ -n "$NEW_PORT" ] && env_set WEB_PORT "$NEW_PORT"
[ -n "$NEW_DB_IMAGE" ] && env_set DB_IMAGE "$NEW_DB_IMAGE"
WEB_PORT="$(env_get WEB_PORT)"; APP_PORT="$(env_get APP_PORT)"
for p in "$WEB_PORT" "$APP_PORT"; do
    if port_in_use "$p"; then
        owner=""
        if command -v ss >/dev/null 2>&1; then
            pid="$(ss -ltnp 2>/dev/null | grep -E "[:.]${p}[[:space:]]" | head -1 | sed -n 's/.*pid=\([0-9]*\).*/\1/p')"
            [ -n "$pid" ] && owner="（占用进程 PID $pid：$(ps -o comm= -p "$pid" 2>/dev/null || echo 未知)）"
        fi
        die "端口 $p 已被占用 $owner" "换端口：./install.sh --port 8090（不要去停别人的服务）"
    fi
    info "端口 $p 空闲"
done

# ---------- 3 磁盘 ----------
EXIT_CODE=2
info "步骤 3/6 磁盘与初始化脚本"
free_kb="$(df -Pk "$BASE_DIR" | awk 'NR==2{print $4}')"
[ -n "$free_kb" ] || free_kb=0
if [ "$free_kb" -lt 2097152 ]; then
    die "可用空间不足 2GB（当前 $((free_kb / 1024)) MB）" "清理磁盘后重试；镜像约 1GB，数据另算"
fi
ok "磁盘可用 $((free_kb / 1024)) MB"

mkdir -p "$DB_INIT_DIR"
if [ "$DRY" != "1" ]; then
    # MySQL 入口按文件名字典序执行，必须加数字前缀保证 schema 先于 data
    cp -f "$RES_DIR/schema.sql"     "$DB_INIT_DIR/01-schema.sql"
    cp -f "$RES_DIR/data.sql"       "$DB_INIT_DIR/02-data.sql"
    if [ -f "$RES_DIR/data_bulk.sql" ]; then
        cp -f "$RES_DIR/data_bulk.sql" "$DB_INIT_DIR/03-data_bulk.sql"
        info "批量菜品数据：03-data_bulk.sql"
    else
        warn "没有 data_bulk.sql，只导入基线数据（2 店 20 菜）"
    fi
    ok "初始化脚本就位：$(ls "$DB_INIT_DIR" | tr '\n' ' ')"
fi

# ---------- 4 镜像 ----------
EXIT_CODE=4
info "步骤 4/6 准备镜像"
APP_VERSION="$(env_get APP_VERSION)"; [ -n "$APP_VERSION" ] || APP_VERSION=1.0.0
APP_VERSION="$(assert_version "$APP_VERSION" ".env 里的 APP_VERSION")"
if [ "$DRY" = "1" ]; then
    [ -n "$OFFLINE" ] && info "试运行：将执行 docker load < $OFFLINE" || info "试运行：将执行 docker compose build app"
else
    if [ -n "$OFFLINE" ]; then
        [ -f "$OFFLINE" ] || die "离线镜像包不存在：$OFFLINE" "确认包已完整上传，或用 sha256sum -c SHA256SUMS.txt 校验"
        info "从离线包加载镜像（目标机无需联网）..."
        docker load -i "$OFFLINE"
        ok "镜像加载完成：$(docker images --format '{{.Repository}}:{{.Tag}}' | grep -E 'blind-box-meal-app|mysql|nginx' | tr '\n' ' ')"
    else
        info "构建后端镜像 blind-box-meal-app:$APP_VERSION ..."
        compose build app
        ok "镜像构建完成"
    fi
fi

# ---------- 5 起服务 ----------
EXIT_CODE=5
info "步骤 5/6 启动容器"
if [ "$DRY" = "1" ]; then
    info "试运行：将执行 docker compose up -d（db → app → web）"
else
    compose up -d
    info "容器已拉起，等待后端初始化（最长约 3 分钟）..."
    compose ps

    # 数据卷里可能留着旧口令：MySQL 在卷已存在时不会改 root 口令，必须先验证一致性，
    # 否则要等 3 分钟健康检查超时，而且报的是 HikariCP 的堆栈，看不出真因。
    info "校验数据库口令与数据卷是否一致"
    if ! docker exec bb-db sh -c 'mysqladmin ping -h 127.0.0.1 -uroot -p"$MYSQL_ROOT_PASSWORD" --silent' >/dev/null 2>&1; then
        old_env="$(ls -1t "$BACKUP_ROOT"/env-*.txt 2>/dev/null | head -1)"
        die "数据卷 bb_db_data 里已有数据库，但它的 root 口令与本次 .env 不一致（MySQL 不会在卷已存在时改口令）"             "三选一：1) 复用旧口令文件：cp \"${old_env:-<你原来那份 .env>}\" $ENV_FILE 后重跑 ./install.sh；2) 把库里的口令改成新的（不动数据）：docker exec bb-db mysql -uroot -p'<旧口令>' -e \"ALTER USER 'root'@'%' IDENTIFIED BY '<新口令>'\"；3) 彻底重来（会删库内数据，先 ./backup.sh）：docker compose -f $SCRIPT_DIR/docker-compose.yml down -v && ./install.sh"
    fi
    ok "数据库口令与数据卷一致"
fi

# ---------- 6 健康检查 ----------
EXIT_CODE=6
info "步骤 6/6 健康检查"
if [ "$DRY" = "1" ]; then
    info "试运行：将以 POST /api/auth/login 返回 200 且 code=0 作为成功判据"
    echo
    echo "[试运行] 以上检查全部通过，去掉 --dry-run 即可真正安装。"
    exit 0
fi

if ! health_wait "http://127.0.0.1:${APP_PORT}" 60; then
    echo
    echo "---- 后端最近 80 行日志 ----"
    docker logs --tail 80 bb-app 2>&1 || true
    die "健康检查超时：后端没能正常响应" "先看上面的日志；数据库口令在 $ENV_FILE；演示账号口令见 README「演示账号」（以 data.sql 为准）"
fi

dish="$(db_count dish)"; shop="$(db_count shop)"; tier="$(db_count box_tier)"; user="$(db_count user)"; orders="$(db_count orders)"
info "库内数据：菜品 $dish，店铺 $shop，档位 $tier，账号 $user，订单 $orders"
if [ "$dish" = "0" ] || [ "$dish" = "?" ]; then
    warn "菜品数为 0：说明数据库卷已存在但没导入过。要么清卷重来（docker compose down -v && ./install.sh），要么手动导入 $DB_INIT_DIR 下的 SQL"
fi

# 上传目录可写检查（容器内以 root 运行，主要看挂载是否成功）
if docker exec bb-app sh -c "test -d /data/uploads && touch /data/uploads/.write_test && rm -f /data/uploads/.write_test" 2>/dev/null; then
    ok "上传目录可写：/data/uploads"
else
    warn "容器内 /data/uploads 不可写：菜品图上传会失败。处理：chmod -R a+rwX $BASE_DIR/server/uploads"
fi

if curl -s -m 5 -o /dev/null "http://127.0.0.1:${WEB_PORT}/"; then
    ok "前端站点可访问：http://127.0.0.1:${WEB_PORT}"
else
    warn "前端站点没响应，检查 docker logs bb-web"
fi

print_ready
ok "安装完成。"
