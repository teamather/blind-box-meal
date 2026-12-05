# 后端运行镜像：只负责把已经打好的 fat jar 跑起来。
# 故意不在镜像里做 mvnw/npm 构建——那需要容器内联网，离线服务器上做不了。
# 基座选 focal（glibc 2.31）+ JDK 17（与 pom 的编译目标一致）：
# CentOS 7 的 3.10 内核跑不了 glibc>=2.34 的镜像（jammy/noble 都是 2.35+）。
# 注意 eclipse-temurin 没有 21-jre-focal 这个 tag，21 只有 jammy/noble/alpine。
FROM eclipse-temurin:17-jre-focal

ENV TZ=Asia/Shanghai \
    LANG=C.UTF-8

WORKDIR /app

# 以 root 运行是刻意的取舍：/data/uploads 是宿主机 bind mount，
# 非 root 用户要能写就得约定 uid 并 chown，运维复杂度不值得（单机演示用途）。
# 需要收紧时改回 USER 并同步 install.sh 里的目录属主处理。
COPY server/target/blind-box-meal-*.jar /app/app.jar

EXPOSE 8080

ENTRYPOINT ["java", "-jar", "/app/app.jar"]
