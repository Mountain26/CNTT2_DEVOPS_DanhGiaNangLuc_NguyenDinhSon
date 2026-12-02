FROM gradle:8.10.2-jdk17-alpine AS builder
WORKDIR /workspace
COPY build.gradle settings.gradle ./
COPY src ./src
RUN gradle bootJar --no-daemon

FROM eclipse-temurin:17-jre-alpine
RUN addgroup -S shop && adduser -S -G shop shop
WORKDIR /app
COPY --from=builder --chown=shop:shop /workspace/build/libs/shoplite.jar /app/app.jar
USER shop
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
