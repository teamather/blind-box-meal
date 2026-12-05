# 部署说明 · Linux / Docker

> 源码仓库中 Linux 部署套件位于 `deploy/linux/`；本文按离线包内的 `deploy-linux/` 布局书写。

目标读者：在 Linux 服务器（含 CentOS 7 这类老系统）上部署「菜品盲盒点餐系统」的开发者。
每个验证点都给出**预期输出**；对不上就停下处理，不要往下走。

- 版本：见 `VERSION`（当前 1.0.0）
- 形态：3 个容器 —— `bb-db`(MySQL) / `bb-app`(Spring Boot jar) / `bb-web`(nginx 静态产物 + 反代)
- 本文最后更新：2026-11-04

## 0. 先做这一步：判定这台机器能不能跑现代镜像

CentOS 7 的内核是 **3.10**，不支持 `clone3` 系统调用；glibc ≥ 2.34 的镜像（Debian 12 / Ubuntu 22.04+ / EL9 / MySQL 9 官方镜像）会在启动时报 `FATAL: kernel too old`。逐条执行：

```
uname -r
cat /etc/os-release | head -2
docker info --format '{{.ServerVersion}} / {{.OperatingSystem}}'
docker run --rm eclipse-temurin:17-jre-focal java -version
docker run --rm eclipse-temurin:21-jre-jammy java -version   # 老内核上这条应该失败
```

预期：
- `uname -r` 形如 `3.10.0-xxx.el7` → 老内核，**必须**用 focal/bullseye/alma8 基座（本套件默认已是）；
- `docker info` 输出版本号 → 引擎可用；若报 `Cannot connect to the Docker daemon` → `systemctl start docker`；
- 第四条打印 `openjdk version "17..."` → JRE 基座可用。**这条失败就别继续了**，先换基座或换机器。
- 第五条在 CentOS 7 上预期**失败**（`FATAL: kernel too old`）；它失败恰好证实必须用 focal/bullseye 基座，在新内核上则会成功。

MySQL 镜像选择（本项目的 `schema.sql` 只用 `ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`，JSON 都存在 VARCHAR/TEXT 里，三者都兼容）：

| 选择 | 设置方式 | 基座 glibc | 备注 |
|---|---|---|---|
| `mysql:8.0-bullseye`（默认） | 不动 `.env` | 2.31 | Debian 11 基座，老内核友好 |
| `mysql:8.0` | `./install.sh --db-image mysql:8.0` | 2.34+（Oracle Linux 9） | 老内核上**待实测**，大概率不行 |
| `mariadb:10.11` | `./install.sh --db-image mariadb:10.11` | 2.31 | 口令变量同名，SQL 兼容本项目 |

## 1. 前置条件（逐项执行）

```
docker --version                  # 预期：Docker version 19.03+ / 20.10+
docker compose version || docker-compose --version   # 预期：v2 或 1.25+
free -m | awk 'NR==2{print $7}'   # 预期：可用内存 >= 1500 MB
df -Pk /opt | awk 'NR==2{print $4}'  # 预期：可用 >= 2GB（镜像约 1GB）
ss -ltn | grep -E ':(8081|8088)'  # 预期：无输出（端口空闲）
```

## 2. 所需文件（缺一不可）

```
blind-box-meal-<版本>/
├── VERSION  README.md
├── images.tar                        离线包才有；在线安装可省
├── SHA256SUMS.txt
├── deploy-linux/  docker-compose.yml nginx.conf _common.sh install.sh status.sh backup.sh rollback.sh upgrade.sh build_package.sh 部署说明-Linux.md
├── server/target/blind-box-meal-<版本>.jar
├── server/src/main/resources/{schema.sql,data.sql,data_bulk.sql}
├── server/uploads/dishes/*.jpg       232 张菜品图
└── web/dist/                         前端构建产物（index.html + assets）
```

校验包新鲜度（交付时会给一行 SHA256）：

```
sha256sum blind-box-meal-<版本>.tar.gz
```
预期：与交付说明里那行**逐字符相同**。不一致就是没传完或被改过，别装。

打包端会做**结构自检**（`index.html` / jar / `schema.sql` / `install.sh` 就位，菜品图数量与源一致，且没有 `uploads/uploads`、`dist/dist` 这类嵌套目录），自检不过就不出包——2026-11-04 实测时真的抓到过一次嵌套导致菜品图 404。

## 3. 安装

```
tar xzf blind-box-meal-1.0.0.tar.gz
cd blind-box-meal-1.0.0/deploy-linux
./install.sh --dry-run                       # 先看计划
./install.sh --offline ../images.tar         # 离线：目标机不联网
./install.sh                                 # 在线：现场 build 镜像
./install.sh --port 80 --db-image mariadb:10.11   # 指定端口 / 换数据库镜像
```

预期输出（逐段）：

| 步骤 | 关键行 |
|---|---|
| 1 前置检查 | `[成功] 构建产物齐全（jar + dist）` |
| 2 端口检查 | `[信息] 端口 8088 空闲`、`[信息] 端口 8081 空闲`；被占用则 `[失败] 端口 xxxx 已被占用（占用进程 PID …）` 并让你换端口 |
| 3 磁盘/初始化 | `[成功] 初始化脚本就位：01-schema.sql 02-data.sql 03-data_bulk.sql` |
| 4 镜像 | `[成功] 镜像加载完成：…`（离线）或 `[成功] 镜像构建完成`（在线） |
| 5 启动 | `docker compose ps` 三个容器 `running`，随后 `[成功] 数据库口令与数据卷一致` |
| 6 健康检查 | `[成功] 健康检查通过：POST /api/auth/login -> HTTP 200 且 code=0`、`[信息] 库内数据：菜品 240，店铺 8，档位 24，账号 10，订单 0` |

口令说明：首次安装会在 `deploy-linux/.env` 生成**随机** MySQL root 口令（权限 600）。它不进镜像、不进包、不进 git，也不打印到日志。
后端连接信息由 `docker-compose.yml` 从该 `.env` 注入环境变量，`application.yml` 本身只保留占位符。

## 4. 验证（必须做）

```
curl -s -X POST http://127.0.0.1:8081/api/auth/login -H 'Content-Type: application/json' -d '{"username":"test","password":"<演示口令>"}'
# 预期：{"code":0,"msg":"success","data":{"user":...,"token":"..."}

curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8088/
# 预期：200

curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8088/api/shops
# 预期：401（未登录，说明 nginx -> app 反代通了；返回 200 也正常，取决于接口是否公开）

curl -s -o /dev/null -w '%{http_code} %{content_type}\n' http://127.0.0.1:8088/uploads/dishes/chuanwei-sichuan-boiled-beef.jpg
# 预期：200 image/jpeg

./status.sh
# 预期：末行 通过 N 项，警告 M 项，失败 0 项
```

浏览器打开 `http://<服务器IP>:8088`（若只绑回环，请通过宿主机 nginx 反代或 SSH 隧道访问），用 `test / <演示口令>` 登录，应看到顾客端工作台、菜品池有真实照片。
`<演示口令>` 见 `server/src/main/resources/data.sql` 演示用户插入语句（仅本地演示，上线前必须修改）。

## 5. 对外发布（默认不公网暴露）

容器端口只绑 `127.0.0.1`。要让外网访问，在宿主机 nginx 加一段反代（**不要**直接把容器端口改成 0.0.0.0）：

```
server {
    listen 80;
    server_name _;
    location / {
        proxy_pass http://127.0.0.1:8088;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        client_max_body_size 12m;
    }
}
```
安全组/防火墙只放行 80（和 22）。若以后接入 SSE：反代必须 `proxy_buffering off;`。

## 5.5 护栏自证（改过任何守卫逻辑都要重跑）

```
./test_guards.sh
```
预期末行：`通过 58 项，未通过 0 项，跳过 1 项（跳过项均为本机环境限制，Linux 上会真跑）`。
这 58 条里每条都有"恶意的真被拦 + 正常的真放行"两个方向，另有非空洞性检查（拦下之后确认副作用没发生）。
它已经抓到过 4 个真问题：`readlink -f` 在 Windows/msys 上对不存在的路径返回空，原代码回退成字面串比较，
带 `..` 的越界路径反而被放行；`mkdir_under` 一度把"命中保留根本身"也拒绝，导致 `build_package.sh` 正常路径跑不起来；
`grep` 找 CR 在 msys 上恒为"通过"（假绿），改成按字节数判定；版本号允许前导 `-`（会被当命令行选项）。

## 6. 备份 / 回滚 / 升级

```
./backup.sh                       # 手动备份一份（mysqldump + uploads tar + .env 副本）
./backup.sh pre-upgrade           # 带标签
./rollback.sh --list              # 可用备份，最新在前
./rollback.sh --dry-run --from <文件>
./rollback.sh --from <文件>       # 需要输入 yes；导入前自动再备份一次当前现场
./upgrade.sh --package <新包.tar.gz>     # 健康检查不过会自动退回旧版本
```

备份位置：`<项目父目录>/<项目名>_backups/`（例：`/opt/blind-box-meal_backups/db/*.sql`），轮转只保留最近 10 份，且只允许删该目录内的 `.sql`。

## 7. 端口速查

| 端口 | 用途 | 绑定 |
|---|---|---|
| 8088 | 前端站点（nginx） | 127.0.0.1 |
| 8081 | 后端 API（调试用） | 127.0.0.1 |
| 3306 | MySQL | **不发布**，仅 compose 内网 |

## 8. 故障排查表

| 现象 | 原因 | 处理 |
|---|---|---|
| `FATAL: kernel too old` | 基座 glibc ≥ 2.34 与 3.10 内核不兼容 | `./install.sh --db-image mariadb:10.11`；JRE 基座换 `17-jre-focal`/`21-jre-focal`，或换系统 |
| `Port is already allocated` | 端口被别的服务占 | `./install.sh --port 8090`，**不要**去停别人的服务 |
| 健康检查超时且日志是 `Access denied for user 'root'@'172.x'` | 数据卷里留着**旧口令**：MySQL 在卷已存在时不会改 root 口令，而新生成的 .env 是新口令 | install.sh 已内置秒级校验并直接给三条出路：复用旧 `.env` / 手动 `ALTER USER` / `down -v` 重来（先 ./backup.sh） |
| 健康检查超时 | 后端连不上库 / jar 缺失 | `docker logs --tail 80 bb-app`；`docker exec bb-db mysql -uroot -p"$MYSQL_ROOT_PASSWORD" -e "show databases"` |
| 页面能开但接口 502 | nginx 反代目标不对 | `docker logs bb-web`；确认 compose 里服务名是 `app` |
| 菜品图 404 | uploads 没挂上或没图 | `./status.sh` 看「菜品图片文件」与「上传目录可写」；`chmod -R a+rwX server/uploads` |
| 图片能传但看不到 | 目录属主与容器内用户不一致 | `chown -R root:root server/uploads && chmod -R a+rwX server/uploads` |
| 中文乱码 | 库/表字符集不是 utf8mb4 | `docker exec bb-db mysql -uroot -p"$MYSQL_ROOT_PASSWORD" -e "show variables like 'character_set_server'"` 应为 utf8mb4 |
| 重复安装报主键冲突 | 卷已存在不会再跑 init 脚本 | 属正常（幂等）；要彻底重来：`docker compose down -v && ./install.sh`（**会删数据，先 ./backup.sh**） |
| `提示 拒绝操作：目标路径为空` | 递归删除目标算空了 | 这是安全闸，按提示补全绝对路径，**不要**去掉守卫 |

## 9. 红线（给执行部署的人）

1. **只动本项目目录**（默认 `/opt/blind-box-meal` 或包所在目录）。同机其它项目目录一律不碰，不"顺手清理"。
2. **破坏性动作前必须先有备份**：`upgrade.sh` 会先 `backup.sh`；`rollback.sh` 会先备份当前现场；`docker compose down -v` 属于删数据，必须人工确认。
3. **递归删除只允许** 项目目录之内、`*_backups` 之内、或 `/tmp` 之下；空串、`.`、`..`、盘根一律拒绝（`rm_rf_under` 已写死）。
4. **口令不进镜像 / 不进包 / 不进 git**：`.env` 权限 600，`application.yml` 只保留环境变量占位符。
5. **健康判定用接口**：`POST /api/auth/login` 返回 200 且 `code=0` 才算成功；端口通但接口 500 也是失败。
6. **端口默认只绑 127.0.0.1**，对外由宿主机反代/安全组决定；不要把 3306 暴露到公网。
