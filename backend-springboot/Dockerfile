# Build stage
FROM maven:3.9.9-eclipse-temurin-21 AS build
WORKDIR /app
COPY pom.xml .
COPY src ./src
# Build the application
RUN mvn clean package -DskipTests

# Run stage
FROM eclipse-temurin:21-jre-alpine
RUN apk add --no-cache postgresql-client curl
WORKDIR /app
RUN addgroup -S turf && adduser -S -G turf turf && mkdir -p /app/uploads /app/backups && chown -R turf:turf /app
COPY --from=build --chown=turf:turf /app/target/solapur-turf-backend-*.jar app.jar
USER turf

# Expose the application port
EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=45s --retries=3 \
  CMD curl -sf http://localhost:8080/api/health || exit 1

# Run the application
ENTRYPOINT ["java", "-XX:+UseG1GC", "-XX:MaxRAMPercentage=75.0", "-jar", "app.jar"]
