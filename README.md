# 菜品盲盒点餐系统

把「今天吃什么」变成惊喜：顾客按价位档下单、勾选忌口，系统随机出餐，开盒揭晓后凭取餐码到店核销。

![Java](https://img.shields.io/badge/Java-17-007396?logo=openjdk&logoColor=white)
![Spring Boot](https://img.shields.io/badge/Spring%20Boot-3.2-6DB33F?logo=springboot&logoColor=white)
![Vue](https://img.shields.io/badge/Vue-3-4FC08D?logo=vuedotjs&logoColor=white)
![Vite](https://img.shields.io/badge/Vite-8-646CFF?logo=vite&logoColor=white)
![MySQL](https://img.shields.io/badge/MySQL-8%2B-4479A1?logo=mysql&logoColor=white)
![License](https://img.shields.io/badge/License-MIT-yellow.svg)

## 功能特性

### 顾客端
- 浏览店铺与盲盒价位档，按忌口（辣 / 香菜 / 葱 / 蒜 / 花生 / 海鲜 / 牛肉 / 猪肉 / 生冷）过滤
- 下单支付后随机出餐，开盒揭晓菜品并生成 6 位取餐码
- 订单列表与详情、取消订单、售后退款、晒单评价

### 商家端
- 维护菜品池与盲盒价位档，上下架、改价、设置每盒道数
- 接单 / 拒单、备餐、输入取餐码核销
- 营业统计：订单量、取消率、接单率、热销菜品

### 管理端
- 顾客 / 商家 / 管理员账号管理，启用禁用与角色调整
- 全平台订单运营：强制取消、售后审批、操作日志
- 登录与下单风控、订单超时自动处理

## 技术栈

| 层 | 技术 |
|---|---|
| 后端 | Spring Boot 3.2、MyBatis-Plus 3.5、POI 5.5、JDK 17、Maven Wrapper |
| 前端 | Vue 3、Vite、Element Plus、Pinia、Vue Router、ECharts、Axios |
| 数据库 | MySQL 8/9（utf8mb4），自实现 token 鉴权 |
| 部署 | Windows 一键脚本、Linux/Docker Compose 套件 |

## 目录结构

```
.
├── server/                 后端 Spring Boot 工程（mvnw / pom.xml / src）
├── web/                    前端 Vue 3 工程（Vite）
├── scripts/                构建、部署、体检、回滚、数据生成与端到端走查
│   ├── deploy.ps1          部署主逻辑
│   ├── status.ps1          只读体检
│   ├── rollback.ps1        数据库回滚
│   ├── build_package.ps1   离线部署包
│   ├── walkthrough.mjs     端到端验收走查
│   └── data/               演示数据与图片清单
├── deploy/
│   ├── windows/            Windows 一键脚本（start / deploy / status / rollback / build_package）
│   ├── linux/              Linux + Docker 部署套件（install / backup / rollback / upgrade 等）
│   └── cloud/              云服务器只读探测脚本
├── docker/                 Dockerfile
├── docs/                   Windows / Linux 部署手册
├── LICENSE
└── README.md
```

## 快速开始

### 环境要求

- JDK 17 及以上
- Node.js 18 及以上、npm
- MySQL 8.0 及以上（本机实测 9.0）

### 1. 建库并导入数据

```bash
mysql -u root -p -e "CREATE DATABASE IF NOT EXISTS blind_box_meal DEFAULT CHARACTER SET utf8mb4;"
mysql -u root -p blind_box_meal < server/src/main/resources/schema.sql
mysql -u root -p blind_box_meal < server/src/main/resources/data.sql
# 可选：8 店 × 30 菜的批量演示数据
mysql -u root -p blind_box_meal < server/src/main/resources/data_bulk.sql
```

### 2. 配置数据库连接

通过环境变量注入，不要把口令写进仓库：

```bash
export DB_URL='jdbc:mysql://localhost:3306/blind_box_meal?useUnicode=true&characterEncoding=utf8&serverTimezone=Asia/Shanghai&useSSL=false&allowPublicKeyRetrieval=true'
export DB_USERNAME='root'
export DB_PASSWORD='你的口令'
```

Windows PowerShell 写法：`$env:DB_URL='...'`、`$env:DB_USERNAME='...'`、`$env:DB_PASSWORD='...'`。

### 3. 启动后端（8080）

```bash
cd server
./mvnw spring-boot:run
```

### 4. 启动前端（5173）

```bash
cd web
npm install
npm run dev
```

浏览器访问 `http://localhost:5173`。种子数据内已包含演示账号，见 `server/src/main/resources/data.sql`。

### 验收走查

后端启动后执行：

```bash
node scripts/walkthrough.mjs
```

覆盖下单、开盒、核销、评价、取消、售后、风控与权限隔离等 101 项断言。

## 部署

### Windows

在项目根目录执行 `deploy/windows/start.bat` 只启动前后端；首次部署可执行 `deploy/windows/deploy.bat`（体检 + 建库 + 导入 + 构建 + 启动 + 健康检查）。详细步骤与排查表见 [docs/部署说明.md](docs/部署说明.md)。

### Linux / Docker

`deploy/linux/` 提供 3 容器编排（`bb-db` / `bb-app` / `bb-web`）：

```bash
cd deploy/linux
./install.sh --dry-run          # 只体检并打印计划
./install.sh                    # 在线构建并启动
./status.sh                     # 体检
./backup.sh                     # 备份数据库与上传目录
```

离线安装、升级与回滚说明见 [docs/部署说明-Linux.md](docs/部署说明-Linux.md)。

## 许可证

本项目基于 [MIT License](LICENSE) 开源。
