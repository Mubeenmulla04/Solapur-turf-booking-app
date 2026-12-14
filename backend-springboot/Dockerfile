# Build stage
FROM maven:3.9.4-eclipse-temurin-17 AS build
WORKDIR /app
COPY pom.xml .
COPY src ./src
# Build the application
RUN mvn clean package -DskipTests

# Run stage
FROM eclipse-temurin:17-jre-alpine
RUN apk add --no-cache postgresql-client
WORKDIR /app
RUN addgroup -S turf && adduser -S -G turf turf && chown turf:turf /app
COPY --from=build --chown=turf:turf /app/target/solapur-turf-backend-*.jar app.jar
USER turf

# Expose the application port
EXPOSE 8080

# Run the application
ENTRYPOINT ["java", "-XX:+UseG1GC", "-XX:MaxRAMPercentage=75.0", "-jar", "app.jar"]
