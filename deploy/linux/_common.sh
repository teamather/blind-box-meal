#!/usr/bin/env bash
# 公共函数：被 install.sh / status.sh / backup.sh / rollback.sh / build_package.sh 复用。
# 目标机是 CentOS 7（bash 4.2），所以只用 POSIX/bash 4 都有的写法，不用 4.3+ 特性。

# ---------- 路径 ----------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# 三个根允许被调用方预置（测试沙箱、非常规安装位置都靠它），否则按脚本位置推导
BASE_DIR="${BASE_DIR:-$(cd "$SCRIPT_DIR/../.." && pwd)}"
ENV_FILE="$SCRIPT_DIR/.env"
DB_INIT_DIR="$SCRIPT_DIR/db-init"
LOG_DIR="${LOG_DIR:-$BASE_DIR/logs}"
BACKUP_ROOT="${BACKUP_ROOT:-$(dirname "$BASE_DIR")/$(basename "$BASE_DIR")_backups}"
BACKUP_DIR="$BACKUP_ROOT/db"
KEEP_BACKUPS="${KEEP_BACKUPS:-10}"
PKG_ROOT="${PKG_ROOT:-$(dirname "$BASE_DIR")/$(basename "$BASE_DIR")_package}"
RES_DIR="$BASE_DIR/server/src/main/resources"
JAR_GLOB="$BASE_DIR/server/target/blind-box-meal-*.jar"
DIST_INDEX="$BASE_DIR/web/dist/index.html"
mkdir -p "$LOG_DIR" 2>/dev/null || true

# ---------- 日志 ----------
_log() {
    local line
    line="[$(date '+%Y-%m-%d %H:%M:%S')] $*"
    echo "$line" | tee -a "$LOG_DIR/deploy.log" >/dev/null 2>&1 || true
    echo "$line"
}
info() { echo "[信息] $*"; _log "INFO  $*" >/dev/null 2>&1; }
ok()   { echo "[成功] $*"; _log "OK    $*" >/dev/null 2>&1; }
warn() { echo "[警告] $*"; _log "WARN  $*" >/dev/null 2>&1; }

die() {
    # $1=结论  $2=可执行的补救命令
    echo "[失败] $1"
    _log "FAIL $1" >/dev/null 2>&1
    if [ -n "${2:-}" ]; then
        echo "[建议] $2"
        _log "ADVICE $2" >/dev/null 2>&1
    fi
    exit "${EXIT_CODE:-1}"
}

# ---------- 前置检查 ----------
require_cmd() {
    command -v "$1" >/dev/null 2>&1 || die "缺少命令：$1" "${2:-请先安装 $1 后重试}"
}

require_file() {
    [ -f "$1" ] || die "缺少文件：$1" "$2"
}

compose() {
    if docker compose version >/dev/null 2>&1; then
        docker compose --env-file "$ENV_FILE" -f "$SCRIPT_DIR/docker-compose.yml" "$@"
    elif command -v docker-compose >/dev/null 2>&1; then
        DOCKER_COMPOSE_VERSION=1 docker-compose --env-file "$ENV_FILE" -f "$SCRIPT_DIR/docker-compose.yml" "$@"
    else
        die "既没有 docker compose 也没有 docker-compose" "安装 Docker 后重试：curl -fsSL https://get.docker.com | sh（CentOS 7 请用 docker-ce 19.03~20.10 系列，见 部署说明-Linux.md 第 2 节）"
    fi
}

port_in_use() {
    # $1=端口；返回 0 表示已被占用
    local p="$1"
    if command -v ss >/dev/null 2>&1; then
        ss -ltn 2>/dev/null | awk '{print $4}' | grep -qE "[:.]${p}\$"
    else
        netstat -ltn 2>/dev/null | grep -qE "[:.]${p}[[:space:]]"
    fi
}

require_docker() {
    require_cmd docker "安装 Docker 引擎并确保当前用户可访问 /var/run/docker.sock"
    docker info >/dev/null 2>&1 || die "docker 守护进程没在跑" "systemctl start docker && systemctl enable docker"
    local k
    k="$(uname -r)"
    info "宿主机内核 $k，Docker $(docker --version | awk '{print $3}' | tr -d ',') 可用"
}

# ---------- 路径包含判定：删、建、写共用同一份规则 ----------
# 2026-11-04 事故复盘有两层：
#   ① cygpath 空输出 -> rm -rf "" -> 删掉当前工作目录；
#   ② 只做字符串前缀比较 -> VERSION 写成 1.0/../../evil 就能越出保留根。
# 所以这里用 readlink -f 取物理路径再比包含关系，并且"拦删也要拦建"。
_bb_allowed_roots() {
    printf '%s\n' "$BASE_DIR" "$BACKUP_ROOT" "$PKG_ROOT" "${TMPDIR:-/tmp}" /var/tmp
}

# 解析并判定：允许则回显物理路径（返回 0），否则打印拒绝原因（返回 70）
bb_resolve_inside() {
    local target="${1:-}" reason="${2:-操作}" allow_root="${3:-}" abs root
    [ -n "$target" ] || { echo "[拒绝] $reason：目标路径为空（空串会被解析成当前工作目录）" >&2; return 70; }
    case "$target" in
        "/"|"."|".."|"./"|"../") echo "[拒绝] $reason：目标 $target 是根或当前目录" >&2; return 70 ;;
    esac
    case "$target" in
        /*) ;;
        *) echo "[拒绝] $reason：$target 不是绝对路径" >&2; return 70 ;;
    esac
    # 先按字面拒绝 .. 段：msys 的 readlink -f 遇到不存在的路径会返回空并退出 1，
    # 若此时回退成原始串做前缀比较，"根/x/../../outside" 会因为以根开头而被误放行（实测踩过）。
    case "/$target/" in
        */../*) echo "[拒绝] $reason：路径里含 .. 段，拒绝按字面比较：$target" >&2; return 70 ;;
    esac
    abs="$(readlink -f "$target" 2>/dev/null)"
    if [ -z "$abs" ]; then
        # 解析不了就按字面（此时已保证不含 ..）继续判定，绝不接受"解析失败=放行"
        abs="$target"
    fi
    abs="${abs%/}"
    case "$abs" in
        ""|"/") echo "[拒绝] $reason：解析结果 '$abs' 不可接受" >&2; return 70 ;;
    esac
    while IFS= read -r root; do
        root="${root%/}"
        [ -n "$root" ] || continue
        case "$abs" in
            "$root") if [ "$allow_root" = "allow-root" ]; then printf '%s
' "$root"; return 0; fi
                     echo "[拒绝] $reason：目标就是保留根 $root 本身" >&2; return 70 ;;
            "$root"/*) printf '%s\n' "$abs"; return 0 ;;
        esac
    done < <(_bb_allowed_roots)
    echo "[拒绝] $reason：$abs 不在允许范围（$BASE_DIR / $BACKUP_ROOT / $PKG_ROOT / tmp）内" >&2
    return 70
}

rm_rf_under() {
    local abs
    abs="$(bb_resolve_inside "${1:-}" "${2:-清理}")" || return 70
    [ -e "$abs" ] || { warn "目标不存在，跳过：$abs"; return 0; }
    echo "[执行] ${2:-清理}：$abs"
    rm -rf "$abs"
}

# 建目录也走同一道闸：拦删不拦建等于没拦（恶意 VERSION 就是靠 mkdir 逃逸的）
mkdir_under() {
    local abs
    # mkdir 到保留根本身是无害的（幂等），只有删除才必须禁止碰保留根
    abs="$(bb_resolve_inside "${1:-}" "${2:-创建目录}" allow-root)" || return 70
    mkdir -p "$abs" || { echo "[拒绝] ${2:-创建目录}：mkdir 失败 $abs" >&2; return 71; }
    printf '%s\n' "$abs"
}

# 写文件：先判定路径合法，再保证父目录存在，最后回显可用路径
mkfile_under() {
    local abs parent
    abs="$(bb_resolve_inside "${1:-}" "${2:-写文件}" allow-root)" || return 70
    parent="$(dirname "$abs")"
    mkdir -p "$parent" || { echo "[拒绝] ${2:-写文件}：无法创建父目录 $parent" >&2; return 71; }
    printf '%s\n' "$abs"
}

# ---------- 版本号：只接受形如 1.0.0 / 1.0.1-rc1，绝不静默清洗 ----------
assert_version() {
    local v="${1:-}" where="${2:-VERSION}"
    [ -n "$v" ] || die "$where 为空，无法确定版本" "把 $where 写成形如 1.0.0"
    case "$v" in
        *[!0-9A-Za-z._-]*) die "$where 含非法字符：[$v]（只允许数字、字母、点、下划线、连字符）" "$where 里不能出现 / \\ 空格 等路径字符" ;;
    esac
    case "$v" in
        .*|-*|*-|*.) die "$where 不能以点/连字符开头或结尾：[$v]" "改成形如 1.0.0 的版本号（前导 - 会被命令行当选项，前导 . 会被当隐藏目录或上级跳转）" ;;
        *..*) die "$where 含连续的点（上级跳转的痕迹）：[$v]" "版本号里不要出现 .." ;;
    esac
    printf '%s' "$v"
}

# ---------- 入包文本必须 LF：带 CR 会让 Linux 上 bash 报 $'\r': command not found ----------
normalize_lf() {
    local dir="${1:-}"
    [ -d "$dir" ] || return 0
    local f
    while IFS= read -r f; do
        [ -n "$f" ] || continue
        tr -d '\r' < "$f" > "$f.lfnorm" && mv -f "$f.lfnorm" "$f"
    done < <(find "$dir" -type f \( -name '*.sh' -o -name '*.yml' -o -name '*.yaml' -o -name '*.conf' -o -name '*.md' \) -print 2>/dev/null)
}

assert_no_cr() {
    local dir="${1:-}" where="${2:-入包文件}" f n bad_list=""
    [ -d "$dir" ] || return 0
    # 不用 grep 找 ：msys/Git Bash 的 grep 读文本文件会吃掉 CR，在 Windows 上恒为"通过"（假绿）。
    # 按字节数判定，跨平台一致。
    while IFS= read -r f; do
        [ -f "$f" ] || continue
        n="$(tr -dc '\r' < "$f" | wc -c | tr -d '[:space:]')"
        [ "${n:-0}" -gt 0 ] && bad_list="$bad_list  $f（$n 个 CR）
"
    done < <(find "$dir" -type f \( -name '*.sh' -o -name '*.yml' -o -name '*.yaml' -o -name '*.conf' -o -name '*.md' \) -print 2>/dev/null)
    if [ -n "$bad_list" ]; then
        printf '%s' "$bad_list" >&2
        die "$where 里仍有带 CR 的文件（上面这些）" "Linux 上 bash 会报 $'\r': command not found；已在入包时做 tr -d '\r' 归一，出现这条说明有新增文件绕过了归一路径"
    fi
}

# ---------- 口令与 .env ----------
rand_hex() {
    local n="${1:-32}" out=""
    if command -v openssl >/dev/null 2>&1; then
        out="$(openssl rand -hex "$n" 2>/dev/null)"
    fi
    if [ -z "$out" ]; then
        out="$(head -c "$n" /dev/urandom | od -An -tx1 | tr -d ' \n')"
    fi
    echo "$out"
}

env_get() {
    local key="$1"
    [ -f "$ENV_FILE" ] || { echo ""; return 0; }
    grep -E "^${key}=" "$ENV_FILE" | tail -1 | cut -d= -f2- | sed 's/^"//; s/"$//'
}

env_set() {
    # 用 awk 原地改键值，值里含 / 和 \ 都不怕（不依赖 sed 分隔符转义）
    local key="$1" val="$2" tmp
    tmp="$(mktemp "${TMPDIR:-/tmp}/bb-env.XXXXXX")" || die "无法创建临时文件" "检查 /tmp 是否可写"
    awk -v k="$key" -v v="$val" '
        BEGIN { found = 0 }
        index($0, k "=") == 1 { print k "=" v; found = 1; next }
        { print }
        END { if (found == 0) print k "=" v }
    ' "$ENV_FILE" > "$tmp" 2>/dev/null || { rm -f "$tmp"; die "改写 .env 失败" "手动编辑 $ENV_FILE"; }
    mv -f "$tmp" "$ENV_FILE"
    chmod 600 "$ENV_FILE"
}

ensure_env() {
    if [ ! -f "$ENV_FILE" ]; then
        local v
        v="$(assert_version "$(cat "$BASE_DIR/VERSION" 2>/dev/null | tr -d '[:space:]')" "$BASE_DIR/VERSION")"
        cat > "$ENV_FILE" <<EOF
# 由 install.sh 生成，权限 600。口令只留在这台机器上，绝不进镜像、不进部署包、不进 git。
APP_VERSION=$v
DB_NAME=blind_box_meal
DB_IMAGE=mysql:8.0-bullseye
MYSQL_ROOT_PASSWORD=$(rand_hex 24)
WEB_PORT=8088
APP_PORT=8081
UPLOAD_HOST_DIR=../server/uploads
DIST_HOST_DIR=../web/dist
EOF
        chmod 600 "$ENV_FILE"
        ok "已生成 $ENV_FILE（随机口令，权限 600）"
    else
        ok "复用已存在的 $ENV_FILE（口令不变）"
    fi
}

# ---------- 数据库 ----------
db_exec() {
    local sql="$1"
    local pw
    pw="$(env_get MYSQL_ROOT_PASSWORD)"
    docker exec -i bb-db sh -c "mysql -N -uroot -p\"\$MYSQL_ROOT_PASSWORD\" --default-character-set=utf8mb4 ${DB_NAME:-blind_box_meal}" <<<"$sql" 2>>"$LOG_DIR/deploy.log"
}

db_count() {
    local table="$1" out
    out="$(db_exec "select count(*) from \`$table\`" 2>/dev/null | tail -1 | tr -d '[:space:]')"
    echo "${out:-?}"
}

# 演示口令只在 data.sql 的演示用户插入语句里维护，这里读取一次用于健康检查
demo_password() {
    local f="$BASE_DIR/server/src/main/resources/data.sql" p=""
    if [ -f "$f" ]; then
        p="$(sed -n "s/.*'admin'[[:space:]]*,[[:space:]]*'\([^']*\)'.*/\1/p" "$f" | head -1)"
    fi
    if [ -z "$p" ]; then p="${DEMO_PASSWORD:-}"; fi
    printf '%s' "$p"
}

# ---------- 健康检查：以接口为准，不看端口 ----------
health_wait() {
    local url_base="$1" tries="${2:-60}" i code body dpass
    dpass="$(demo_password)"
    for ((i = 1; i <= tries; i++)); do
        body="$(curl -s -m 5 -o /dev/null -w '%{http_code}' -X POST "$url_base/api/auth/login" \
                -H 'Content-Type: application/json' \
                -d "{\"username\":\"test\",\"password\":\"$dpass\"}" 2>/dev/null)"
        code="$body"
        if [ "$code" = "200" ]; then
            local detail
            detail="$(curl -s -m 5 -X POST "$url_base/api/auth/login" -H 'Content-Type: application/json' \
                      -d "{\"username\":\"test\",\"password\":\"$dpass\"}" 2>/dev/null | grep -o '"code":[0-9]*' | head -1)"
            if [ "$detail" = '"code":0' ]; then
                ok "健康检查通过：POST /api/auth/login -> HTTP 200 且 code=0"
                return 0
            fi
        fi
        sleep 3
    done
    return 1
}

print_ready() {
    local web_port app_port
    web_port="$(env_get WEB_PORT)"; [ -n "$web_port" ] || web_port=8088
    app_port="$(env_get APP_PORT)"; [ -n "$app_port" ] || app_port=8081
    echo
    echo "---------------- 访问入口 ----------------"
    echo "  站点（对外）  ：http://127.0.0.1:${web_port}    （公网请由宿主机 nginx 反代到这里）"
    echo "  后端（仅回环）：http://127.0.0.1:${app_port}/api"
    echo "  演示账号      ：admin / test / shop1 / shop2（口令见 README「演示账号」，仅本地演示，上线前必须修改）"
    echo "  容器状态      ：docker compose -f $SCRIPT_DIR/docker-compose.yml ps"
    echo "  日志          ：$LOG_DIR/deploy.log 与 docker logs bb-app"
}
