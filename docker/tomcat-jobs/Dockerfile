FROM tomcat:9.0.112-jdk8-temurin

# Remove default apps from base image.
RUN rm -rf /usr/local/tomcat/webapps/*

# Build argument must point to a WAR file inside the Docker build context.
ARG WAR_FILE=cloudfuze.war
COPY ${WAR_FILE} /usr/local/tomcat/webapps/cloudfuze.war

EXPOSE 8080

CMD ["catalina.sh", "run"]
