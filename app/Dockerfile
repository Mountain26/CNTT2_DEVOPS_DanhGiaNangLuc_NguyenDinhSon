FROM gradle:8.10.2-jdk17-alpine AS builder
WORKDIR /workspace
COPY build.gradle settings.gradle ./
COPY src ./src
RUN gradle bootJar --no-daemon
RUN jlink \
      --add-modules java.base,java.logging,java.xml,java.sql,java.naming,java.desktop,java.management,java.security.jgss,java.instrument,jdk.unsupported,jdk.crypto.ec \
      --strip-debug \
      --no-man-pages \
      --no-header-files \
      --compress=2 \
      --output /jre

FROM alpine:3.21
RUN addgroup -S shop && adduser -S -G shop shop
ENV JAVA_HOME=/opt/jre
ENV PATH="${JAVA_HOME}/bin:${PATH}"
COPY --from=builder /jre /opt/jre
WORKDIR /app
COPY --from=builder --chown=shop:shop /workspace/build/libs/shoplite.jar /app/app.jar
USER shop
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
