#!/usr/bin/env bash
# 服务器只读盘点：搞清楚已有 Docker 部署的结构、类型、端口、反代与域名归属。
# 一条写操作都没有：不启动、不停止、不删除、不改配置、不 reload。
# 用法： bash inspect-server.sh            （把输出整段回传）
set -uo pipefail

line() { printf '\n========== %s ==========\n' "$1"; }
sub()  { printf '\n--- %s ---\n' "$1"; }

echo "服务器只读盘点 · $(date '+%Y-%m-%d %H:%M:%S %Z')"
echo "主机名：$(hostname 2>/dev/null)  内核：$(uname -r)"

line "1 系统与资源"
[ -f /etc/os-release ] && head -3 /etc/os-release || cat /etc/redhat-release 2>/dev/null
echo "内存：$(free -m | awk 'NR==2{print $2"MB 总 / "$7"MB 可用"}')"
echo "CPU：$(nproc 2>/dev/null || echo 未知) 核  负载：$(cat /proc/loadavg 2>/dev/null)"
df -h / /var /opt 2>/dev/null | sort -u

line "2 Docker 本体"
if ! command -v docker >/dev/null 2>&1; then
    echo "docker：未安装"
else
    docker --version
    docker info --format 'Server={{.ServerVersion}} 存储驱动={{.Driver}} 根目录={{.DockerRootDir}} Cgroup={{.CgroupVersion}}' 2>&1 | head -2
    sub "运行中的容器（名字 | 镜像 | 端口 | 状态）"
    docker ps --format '{{.Names}} | {{.Image}} | {{.Ports}} | {{.Status}}' 2>/dev/null
    sub "全部容器（含已停）"
    docker ps -a --format '{{.Names}} | {{.Image}} | {{.Status}}' 2>/dev/null | head -40
    sub "Compose 项目（这决定了它们是 compose 管还是 docker run 手搓的）"
    docker compose ls -a 2>/dev/null || echo "（docker compose 命令不可用）"
    sub "网络（看有没有共享的反代网络）"
    docker network ls 2>/dev/null
    sub "数据卷与占用"
    docker volume ls 2>/dev/null | head -40
    sub "镜像种类"
    docker images --format '{{.Repository}}:{{.Tag}} | {{.Size}}' 2>/dev/null | head -40
fi

line "3 每个容器的细节（端口/挂载/网络/重启策略/所属项目）"
if command -v docker >/dev/null 2>&1; then
    for c in $(docker ps -a --format '{{.Names}}' 2>/dev/null); do
        sub "容器 $c"
        docker inspect "$c" --format '
镜像：{{.Config.Image}}
状态：{{.State.Status}}  重启策略：{{.HostConfig.RestartPolicy.Name}}
端口映射：{{range $p, $conf := .NetworkSettings.Ports}}{{$p}} -> {{range $conf}}{{.HostIp}}:{{.HostPort}} {{end}}; {{end}}
网络：{{range $n, $v := .NetworkSettings.Networks}}{{$n}}({{$v.IPAddress}}) {{end}}
挂载：{{range .Mounts}}{{.Type}}:{{if .Name}}{{.Name}}{{else}}{{.Source}}{{end}} -> {{.Destination}}({{if .RW}}rw{{else}}ro{{end}}) {{end}}
Compose 项目：{{index .Config.Labels "com.docker.compose.project"}}  工作目录：{{index .Config.Labels "com.docker.compose.project.working_dir"}}
' 2>/dev/null
        envs="$(docker inspect "$c" --format '{{range .Config.Env}}{{println .}}{{end}}' 2>/dev/null \
                | grep -iE 'VIRTUAL_HOST|LETSENCRYPT|DOMAIN|SERVER_NAME|TZ|MYSQL_DATABASE|POSTGRES_DB' | grep -viE 'PASSWORD|SECRET|TOKEN|KEY' | head -8)"
        [ -n "$envs" ] && printf '关键环境变量（已过滤凭据）：\n%s\n' "$envs"
    done
fi

line "4 反代与域名归属（谁占着 80/443）"
if command -v ss >/dev/null 2>&1; then
    ss -ltnp 2>/dev/null | grep -E ':(80|443|8080|8081|8088|3000|3306|5432|6379)\b' || echo "80/443 等常用端口无监听"
else
    netstat -ltnp 2>/dev/null | grep -E ':(80|443)\b' || echo "无法枚举端口"
fi
sub "反代进程"
ps -eo pid,comm,args 2>/dev/null | grep -iE 'nginx|caddy|traefik|apache|httpd|openresty' | grep -v grep | head -12
sub "安装位置与配置目录（只列目录，不打印内容）"
for d in /etc/nginx /usr/local/nginx/conf /www/server/nginx/conf /etc/caddy /etc/traefik /opt/traefik; do
    [ -e "$d" ] && echo "存在：$d（$(ls -1 "$d" 2>/dev/null | head -8 | tr '\n' ' ')）"
done
sub "宝塔面板（很常见，配置由面板生成，手改会被覆盖）"
[ -d /www/server/panel ] && echo "宝塔：已安装（/www/server/panel），站点配置通常在 /www/server/nginx/conf/vhost/" || echo "宝塔：未检测到"

line "5 现有站点与域名（只读解析，不修改）"
if command -v nginx >/dev/null 2>&1 && nginx -t >/dev/null 2>&1; then
    echo "本机 nginx 配置里出现的 server_name 与上游："
    nginx -T 2>/dev/null | awk '
        /server_name/ {gsub(/;/, "", $0); print "  server_name:" substr($0, index($0,"server_name")+11)}
        /proxy_pass/  {gsub(/;/, "", $0); print "  proxy_pass :" $2}
    ' | sort -u | head -40
else
    echo "未找到可用的 nginx -T（可能用的是 caddy/traefik/宝塔，请看上一节目录）"
fi
sub "这些域名是否真的解析到本机"
ips="$(hostname -I 2>/dev/null | tr ' ' '\n' | grep -vE '^$' | head -5)"
echo "本机内网地址：$(echo "$ips" | tr '\n' ' ')"
for h in $(nginx -T 2>/dev/null | grep -oE 'server_name[[:space:]]+[^;]+' | sed 's/server_name[[:space:]]*//' | tr ' ' '\n' | grep -vE '^(_|localhost|127\.0\.0\.1)$' | sort -u | head -12); do
    printf '  %-40s -> %s\n' "$h" "$(getent hosts "$h" 2>/dev/null | awk '{print $1}' | head -1)"
done
sub "证书（只列到期时间）"
if command -v openssl >/dev/null 2>&1; then
    for f in $(ls /etc/letsencrypt/live/*/fullchain.pem /www/server/panel/vhost/cert/*/fullchain.pem 2>/dev/null | head -10); do
        printf '  %-70s %s\n' "$f" "$(openssl x509 -enddate -noout -in "$f" 2>/dev/null | cut -d= -f2)"
    done
fi

line "6 宿主机服务与自启（避免重启后冲突）"
systemctl list-units --type=service --state=running 2>/dev/null | grep -iE 'docker|nginx|mysql|redis|postgres|java|node' | head -10
echo "docker 是否开机自启：$(systemctl is-enabled docker 2>/dev/null || echo 未知)"

line "7 磁盘上可能与'个人展示页'相关的东西（只看目录名）"
for d in /www/wwwroot /opt /srv /home /root; do
    [ -d "$d" ] && { echo "--- $d ---"; ls -1 "$d" 2>/dev/null | head -15; }
done

line "8 结论提示（人工填写）"
cat <<'EOF'
把上面结果按下面几项填出来，再决定本系统怎么共存：
- 现有部署类型：compose 项目（几个）/ docker run 手搓（几个）/ 有无共享反代网络
- 反代形态：宿主机 nginx / 宝塔 / caddy / traefik / 无
- 已被占用的端口：80 443 8080 8081 8088 ...
- 已存在的域名与证书：...
- 本系统建议：独立端口 8088（不碰 80/443）或 新子域名（需人工先去 DNS 加 A 记录）
EOF
echo
echo "盘点结束：以上全部为只读命令，未做任何修改。"
