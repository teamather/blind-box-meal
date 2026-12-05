#!/usr/bin/env bash
# 护栏自证：每条规则都要有「恶意的真被拦」+「正常的真放行」，外加非空洞性检查（拦下之后副作用确实没发生）。
# 只测"调用没报错"是假绿灯。
# 用法： ./test_guards.sh        全程只在临时沙箱里活动，不碰项目文件。
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SANDBOX="$(mktemp -d "${TMPDIR:-/tmp}/bb-guards.XXXXXX")" || { echo "无法创建沙箱"; exit 2; }

export BASE_DIR="$SANDBOX/proj" BACKUP_ROOT="$SANDBOX/proj_backups" PKG_ROOT="$SANDBOX/proj_package" LOG_DIR="$SANDBOX/logs"
mkdir -p "$BASE_DIR" "$BACKUP_ROOT" "$PKG_ROOT" "$LOG_DIR"

# shellcheck source=_common.sh
source "$SCRIPT_DIR/_common.sh"

# 关键：把允许根收窄成沙箱内那三个。否则沙箱本身就在 /tmp 里，
# 而 /tmp 是默认允许根，"越界"用例根本没越出去（上一版就是这么假绿了 4 条）。
_bb_allowed_roots() { printf '%s\n' "$BASE_DIR" "$BACKUP_ROOT" "$PKG_ROOT"; }
OUTSIDE="$SANDBOX/outside"          # 明确不在允许根内的位置
mkdir -p "$OUTSIDE"

PASS=0; FAIL=0; SKIPN=0
ok()  { PASS=$((PASS + 1)); printf '  [通过] %s\n' "$1"; }
bad() { FAIL=$((FAIL + 1)); printf '  [未通过] %s —— %s\n' "$1" "${2:-}"; }
rej() { local d="$1"; shift; ( "$@" >/dev/null 2>&1 ); local rc=$?
      [ "$rc" -ne 0 ] && ok "$d（返回 $rc）" || bad "$d" "本该拒绝却放行"; }
alw() { local d="$1"; shift; ( "$@" >/dev/null 2>&1 ); local rc=$?
      [ "$rc" -eq 0 ] && ok "$d" || bad "$d" "本该放行却拒绝（返回 $rc）"; }

v()  { assert_version "$1" >/dev/null; }
r()  { bb_resolve_inside "$1" t >/dev/null; }
mk() { mkdir_under "$1" t >/dev/null; }
rf() { rm_rf_under "$1" t >/dev/null; }
mf() { mkfile_under "$1" t >/dev/null; }
ac() { assert_no_cr "$1" t; }

echo "== 1 assert_version =="
for x in 1.0.0 1.0.1-rc1 2.10 1.0.0_beta; do alw "接受 [$x]" v "$x"; done
for x in "" "1.0/../../evil" "1.0\..\..\evil" " 1.0.1" "1.0 1" "..1.0" "-1.0" "1.0-" "1.0." "1.0..1" "1.0;rm -rf /" "1.0*" "/etc/passwd"; do
    rej "拒绝 [$x]" v "$x"
done
out="$( (v '1.0/../../evil') 2>/dev/null )"
[ -z "$out" ] && ok "恶意版本不产出字符串（不是静默清洗后继续）" || bad "恶意版本仍有输出" "$out"

echo "== 2 bb_resolve_inside 物理包含判定 =="
alw "放行包根之内"     r "$PKG_ROOT/blind-box-meal-1.0.0"
alw "放行项目根之内"   r "$BASE_DIR/sub/deep"
alw "放行备份根之内"   r "$BACKUP_ROOT/db"
rej "拒绝空串"         r ""
rej "拒绝 ."           r "."
rej "拒绝 .."          r ".."
rej "拒绝 /"           r "/"
rej "拒绝相对路径"     r "build/out"
rej "拒绝保留根本身"   r "$PKG_ROOT"
rej "拒绝 ../../ 越界" r "$PKG_ROOT/x/../../outside"
rej "拒绝越出到沙箱"   r "$OUTSIDE/whatever"
rej "拒绝无关绝对路径" r "/etc"
alw "放行尚不存在但干净的新路径" r "$PKG_ROOT/does-not-exist-yet"

echo "== 3 mkdir_under：拦删也要拦建 =="
rej "拒绝恶意 STAGE" mk "$PKG_ROOT/blind-box-meal-1.0/../../escaped-dir"
[ -e "$PKG_ROOT/../../escaped-dir" ] || [ -e "$OUTSIDE/escaped-dir" ] && bad "越界目录被创建了" "只拦删不拦建" || ok "越界目录确实没被创建"
alw "正常 STAGE 可创建" mk "$PKG_ROOT/blind-box-meal-1.0.0"
[ -d "$PKG_ROOT/blind-box-meal-1.0.0" ] && ok "正常路径真的建出来了" || bad "正常路径没建成"

echo "== 4 rm_rf_under =="
rej "拒绝删空串"        rf ""
rej "拒绝删保留根"      rf "$PKG_ROOT"
[ -d "$PKG_ROOT" ] && ok "保留根没被删" || bad "保留根被删了"
mkdir -p "$PKG_ROOT/todelete"
alw "删允许根内目录"    rf "$PKG_ROOT/todelete"
[ -d "$PKG_ROOT/todelete" ] && bad "该删的没删掉" || ok "该删的确实删掉了"
alw "目标不存在时安全跳过" rf "$PKG_ROOT/never-existed"
rej "拒绝删沙箱外目录"  rf "$OUTSIDE"
[ -d "$OUTSIDE" ] && ok "沙箱外目录没被动" || bad "沙箱外目录被删了" ""

echo "== 5 mkfile_under =="
rej "拒绝越界包名"   mf "$PKG_ROOT/../../evil.tar.gz"
[ -e "$SANDBOX/evil.tar.gz" ] && bad "越界文件路径被放行" || ok "越界文件路径没被建出父目录"
alw "允许包根内文件" mf "$PKG_ROOT/sub/ok.tar.gz"
[ -d "$PKG_ROOT/sub" ] && ok "父目录被自动建出" || bad "父目录没建"

echo "== 6 CR 检测与归一 =="
mkdir -p "$SANDBOX/mix"
printf 'a\r\nb\r\n' > "$SANDBOX/mix/crlf.sh"
printf 'a\nb\n'     > "$SANDBOX/mix/lf.sh"
rej "带 CR 的文件被出厂校验拦下" ac "$SANDBOX/mix"     # msys 的 grep 会吃 CR，这里必须靠 tr 数字节
rm -f "$SANDBOX/mix/crlf.sh"
alw "纯 LF 目录通过出厂校验" ac "$SANDBOX/mix"
printf 'x\r\ny\r\n' > "$SANDBOX/mix/back.sh"
normalize_lf "$SANDBOX/mix"
n="$(tr -dc '\r' < "$SANDBOX/mix/back.sh" | wc -c | tr -d '[:space:]')"
[ "${n:-0}" = "0" ] && ok "normalize_lf 去掉了 CR" || bad "normalize_lf 后仍有 $n 个 CR"

echo "== 7 解包包含判定（upgrade.sh 用的同一招，含符号链接） =="
mkdir -p "$SANDBOX/tmpx"
inner="$SANDBOX/tmpx/inner-1.0.1"; mkdir -p "$inner"
tp="$(readlink -f "$SANDBOX/tmpx")"; ip="$(readlink -f "$inner")"
case "$ip" in "$tp"/*) ok "临时目录内的普通解包被接受" ;; *) bad "正常解包被误拒" "$ip" ;; esac
if ln -s "$OUTSIDE" "$SANDBOX/tmpx/evil" 2>/dev/null && [ -L "$SANDBOX/tmpx/evil" ]; then
    ep="$(readlink -f "$SANDBOX/tmpx/evil/sub")"
    case "$ep" in
        "$tp"/*) bad "符号链接逃逸没被发现" "$ep" ;;
        *) ok "符号链接指向临时目录之外会被拒（$ep）" ;;
    esac
else
    SKIPN=$((SKIPN + 1))
    printf '  [跳过] 符号链接用例：本机（Git Bash 无管理员权限）建不出真符号链接，Linux 上这条才成立
'
fi

echo "== 8 自我体检：入包文件自己必须干净 =="
# 只查会进包的那几个文件，db-init/ 是本地生成的副本（SQL 带 CRLF 无所谓），不在范围内
cr_total=0
for f in "$SCRIPT_DIR"/*.sh "$SCRIPT_DIR"/*.yml "$SCRIPT_DIR"/*.conf "$SCRIPT_DIR"/*.md; do
    [ -f "$f" ] || continue
    case "$(basename "$f")" in *.md) [ "$(basename "$f")" = "部署说明-Linux.md" ] || continue ;; esac
    n="$(tr -dc '' < "$f" | wc -c | tr -d '[:space:]')"
    [ "${n:-0}" -gt 0 ] && { printf '  %s 有 %s 个 CR
' "$(basename "$f")" "$n"; cr_total=$((cr_total + n)); }
done
[ "$cr_total" = "0" ] && ok "入包脚本/配置/说明全部 LF 无 CR" || bad "入包文件里有 CR" "$cr_total 个"

# 裸 rm -rf：只统计真正的命令行（去掉注释行），且必须出现在 _common.sh 的 rm_rf_under 里
bare="$(awk '!/^[[:space:]]*#/ && /rm -rf/ {print FILENAME":"FNR": "$0}' "$SCRIPT_DIR"/*.sh 2>/dev/null | grep -v 'test_guards.sh' || true)"
if [ -z "$bare" ]; then
    ok "除 rm_rf_under 内部之外没有裸 rm -rf"
else
    case "$bare" in
        *"_common.sh"*) : ;;   # _common.sh 里那一行就是守卫本体
    esac
    offenders="$(printf '%s
' "$bare" | grep -v '^.*_common\.sh:' || true)"
    [ -z "$offenders" ] && ok "唯一的 rm -rf 在 _common.sh 的守卫内部" || bad "存在绕过守卫的裸 rm -rf" "$(printf '%s' "$offenders" | head -3 | tr '
' ' ')"
fi

# 规则只有一份：其它脚本里不该再出现自己实现的包含判定
# 查函数定义而不是查文案：上一版用错误消息当特征串，结果匹配到了这条检查自己
dup="$(grep -l 'bb_resolve_inside()' "$SCRIPT_DIR"/*.sh 2>/dev/null | grep -v -e _common.sh -e test_guards.sh || true)"
[ -z "$dup" ] && ok "包含判定只有 _common.sh 一份实现" || bad "规则被复制粘贴了" "$dup"

echo "== 9 原始失败载荷：恶意 VERSION 走 build_package.sh 的推导链 =="
derive() {
    local out_dir stage tarball
    out_dir="$(mkdir_under "$PKG_ROOT" "包输出目录")" || return 70
    VERSION="$(assert_version "$(cat "$BASE_DIR/VERSION" 2>/dev/null | tr -d '[:space:]')" "$BASE_DIR/VERSION")" || return 70
    stage="$out_dir/blind-box-meal-$VERSION"
    tarball="$(mkfile_under "$out_dir/blind-box-meal-$VERSION.tar.gz" "离线包路径")" || return 70
    mkdir_under "$stage" "暂存目录" >/dev/null || return 70
    printf '%s
%s
' "$stage" "$tarball"
}
printf '1.0/../../escaped-by-version' > "$BASE_DIR/VERSION"
( derive >/dev/null 2>&1 ); rc=$?
[ "$rc" -ne 0 ] && ok "恶意 VERSION 在推导链里被拒（返回 $rc）" || bad "恶意 VERSION 走通了推导链"
[ -e "$SANDBOX/escaped-by-version" ] || [ -e "$SANDBOX/proj_package/blind-box-meal-1.0/../../escaped-by-version" ]     && bad "越界目标被创建（只拦删不拦建）" || ok "越界目标确实没被创建"
printf '1.0\..\..\evil' > "$BASE_DIR/VERSION"
( derive >/dev/null 2>&1 ); rc=$?
[ "$rc" -ne 0 ] && ok "反斜杠变体同样被拒（返回 $rc）" || bad "反斜杠变体走通了"
printf '1.2.3-rc2' > "$BASE_DIR/VERSION"
out="$( derive 2>/dev/null )"; rc=$?
if [ "$rc" = "0" ] && printf '%s' "$out" | grep -q "^$PKG_ROOT/blind-box-meal-1.2.3-rc2\$"; then
    ok "正常版本仍能走通并落在包根内（非空洞性的正面对照）"
else
    bad "正常版本被误拒或落点不对" "rc=$rc out=$(printf '%s' "$out" | tr '
' ' ')"
fi

# 沙箱清理：只删自己用 mktemp 建的那个，且必须仍在 /tmp 之下
case "$(readlink -f "$SANDBOX")" in
    /tmp/*|"${TMPDIR:-/tmp}"/*) rm -rf "$SANDBOX" ;;
    *) echo "[警告] 沙箱路径异常，未清理：$SANDBOX" ;;
esac

echo
echo "---------------- 结果 ----------------"
echo "通过 $PASS 项，未通过 $FAIL 项，跳过 $SKIPN 项（跳过项均为本机环境限制，Linux 上会真跑）"
[ "$FAIL" -eq 0 ] || echo "有护栏不成立：只跑过正常路径的守卫不算守卫。"
[ "$FAIL" -eq 0 ]
