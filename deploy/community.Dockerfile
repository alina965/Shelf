FROM eclipse-temurin:21-jdk@sha256:a23dfdaf46f0fed2a5332565fe504fc02cfe0149ca68f6a58722ab96020cf68d AS build

WORKDIR /src
COPY gradlew ./
COPY gradle/ gradle/
RUN sed -i 's/\r$//' gradlew \
    && sed -i 's/^networkTimeout=.*/networkTimeout=120000/; s/^retries=.*/retries=2/' gradle/wrapper/gradle-wrapper.properties \
    && sh ./gradlew --version

COPY settings.gradle.kts build.gradle.kts ./
COPY src/ src/
RUN --mount=type=cache,target=/root/.gradle/caches \
    sed -i '1i pluginManagement { repositories { mavenCentral(); gradlePluginPortal() } }' settings.gradle.kts \
    && sh ./gradlew --no-daemon bootJar \
    && cp build/libs/*.jar /community.jar

FROM eclipse-temurin:21-jre@sha256:29a28010cbba870b62ada5c495c258393aef8476c9ba886059de4901024bbd6b

WORKDIR /app
RUN mkdir logs storage && chown 10001:10001 logs storage
COPY --from=build /community.jar ./community.jar
USER 10001:10001
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "community.jar"]
