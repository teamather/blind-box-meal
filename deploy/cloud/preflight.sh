#!/usr/bin/env bash
# 只读探测：部署前的第一步。不安装、不修改、不删除任何东西。
# 用法： bash preflight.sh            （在目标服务器上执行，把输出整段回传）
set -uo pipefail

line() { printf '\n========== %s ==========\n' "$1"; }

echo "菜品盲盒点餐系统 · 服务器只读探测"
echo "时间：$(date '+%Y-%m-%d %H:%M:%S %Z')"

line "1 系统"
uname -a
[ -f /etc/os-release ] && head -4 /etc/os-release || cat /etc/redhat-release 2>/dev/null
echo "内核：$(uname -r)"

line "2 内核与 glibc（决定能不能跑新基座镜像）"
GLIBC="$(ldd --version 2>/dev/null | head -1)"
echo "宿主 glibc：$GLIBC"
case "$(uname -r)" in
    3.10.*) echo "判定：CentOS 7 级别的老内核（无 clone3）。只能用 focal/bullseye/alma8 基座，MySQL 建议 mariadb:10.11。" ;;
    4.*|5.*|6.*) echo "判定：较新内核，主流镜像可用。" ;;
    *) echo "判定：未知内核系列，请按实测为准。" ;;
esac

line "3 Docker"
if command -v docker >/dev/null 2>&1; then
    docker --version
    docker info --format 'Server={{.ServerVersion}} OS={{.OperatingSystem}} 存储驱动={{.Driver}}' 2>&1 | head -2
    if docker info >/dev/null 2>&1; then echo "守护进程：可用"; else echo "守护进程：不可用（需要 systemctl start docker 或把当前用户加入 docker 组）"; fi
    docker compose version 2>/dev/null || docker-compose --version 2>/dev/null || echo "compose：未安装（可用 docker-compose 或改用单容器方案）"
    echo "--- 现有容器（不会动它们）---"
    docker ps -a --format '{{.Names}} | {{.Image}} | {{.Status}}' 2>/dev/null | head -20
    echo "--- 现有镜像 ---"
    docker images --format '{{.Repository}}:{{.Tag}} | {{.Size}}' 2>/dev/null | head -20
else
    echo "docker：未安装"
fi

line "4 端口占用（8081 后端 / 8088 前端 / 80 对外 / 3306 数据库）"
if command -v ss >/dev/null 2>&1; then
    for p in 80 443 3306 8081 8088 8080; do
        hit="$(ss -ltnp 2>/dev/null | grep -E "[:.]${p}[[:space:]]" | head -1)"
        [ -n "$hit" ] && echo "端口 $p 已占用：$hit" || echo "端口 $p 空闲"
    done
else
    netstat -ltnp 2>/dev/null | grep -E ':(80|443|3306|8081|8088|8080)[[:space:]]' || echo "无明显占用"
fi

line "5 资源"
free -m | awk 'NR<=2{print}'
echo "磁盘："
df -h / /opt /var 2>/dev/null | sort -u
echo "CPU 核数：$(nproc 2>/dev/null || echo 未知)"
echo "负载：$(cat /proc/loadavg 2>/dev/null || echo 未知)"

line "6 外网与镜像源"
if command -v curl >/dev/null 2>&1; then
    for u in https://registry-1.docker.io/v2/ https://docker.1ms.run/v2/; do
        code="$(curl -s -m 8 -o /dev/null -w '%{http_code}' "$u" 2>/dev/null || echo 000)"
        echo "$u -> HTTP $code"
    done
else
    echo "curl 不存在，无法测外网"
fi

line "7 目标目录与已有实例"
for d in /opt/blind-box-meal /root/blind-box-meal ./blind-box-meal-1.0.0; do
    [ -e "$d" ] && echo "存在：$d（内容 $(ls -1 "$d" 2>/dev/null | wc -l | tr -d ' ') 项）" || echo "不存在：$d"
done
[ -e /var/run/docker.sock ] && echo "docker.sock：存在" || echo "docker.sock：不存在"

line "8 防火墙"
systemctl is-active firewalld 2>/dev/null || echo "firewalld：未运行/未知"
command -v iptables >/dev/null 2>&1 && echo "iptables 规则数：$(iptables -S 2>/dev/null | wc -l | tr -d ' ')" || echo "iptables：不可用"

echo
echo "探测结束。以上全部为只读命令，未做任何修改。"
