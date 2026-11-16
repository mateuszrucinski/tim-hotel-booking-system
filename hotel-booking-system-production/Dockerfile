FROM maven:3.9.9-eclipse-temurin-21 AS build

WORKDIR /app

#kopiujemy sam pox.xml aby pobrac zaleznosci wszystkie najpierw
COPY pom.xml .
RUN mvn -B dependency:go-offline

COPY src ./src

#profil production (Vaadin zbuduje frontend)
RUN mvn -B -Pproduction -DskipTests package


#lekki obraz runtime
FROM eclipse-temurin:21-jre

WORKDIR /app

COPY --from=build /app/target/*.jar app.jar

EXPOSE 8080

#production mode bo inaczej vaadin failuje na produkcji
ENTRYPOINT ["java", "-Dvaadin.productionMode=true", "-jar", "/app/app.jar"]
