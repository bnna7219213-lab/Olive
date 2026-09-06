# Olive Backend Dockerfile
# 多阶段构建: Maven 编译 + JRE 运行

# ===== 构建阶段 =====
FROM maven:3.9-eclipse-temurin-17 AS builder
WORKDIR /build
COPY pom.xml .
RUN mvn dependency:go-offline -B
COPY src ./src
RUN mvn clean package -DskipTests -B
RUN mv target/*.jar target/app.jar

# ===== 运行阶段 =====
FROM eclipse-temurin:17-jre
WORKDIR /app

# 创建非root用户
RUN groupadd -r olive && useradd -r -g olive olive

# 安装 curl 用于健康检查
RUN apt-get update && apt-get install -y --no-install-recommends curl && rm -rf /var/lib/apt/lists/*

COPY --from=builder /build/target/app.jar app.jar

RUN mkdir -p logs uploads recordings && chown -R olive:olive /app

USER olive

EXPOSE 9090

HEALTHCHECK --interval=15s --timeout=5s --retries=3 \
  CMD curl -f http://localhost:9090/api/srs/status || exit 1

ENTRYPOINT ["java", "-jar", "app.jar"]
