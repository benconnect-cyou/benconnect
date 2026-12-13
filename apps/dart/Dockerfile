FROM dart:3.14.3 AS build
WORKDIR /app
COPY pubspec.yaml ./
COPY bin ./bin
COPY lib ./lib
RUN dart pub get && dart compile exe bin/server.dart -o /app/benconnect && dart compile exe bin/worker.dart -o /app/worker

FROM dart:3.14.3
WORKDIR /app
COPY --from=build /app/benconnect ./benconnect
COPY --from=build /app/worker ./worker
COPY web ./web
ENV HOST=0.0.0.0 PORT=8080
EXPOSE 8080
CMD ["./benconnect"]
