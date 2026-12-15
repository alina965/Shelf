FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build

ARG PROJECT
WORKDIR /src

COPY ${PROJECT}.csproj ./
RUN dotnet restore "${PROJECT}.csproj"

COPY . ./
RUN dotnet publish "${PROJECT}.csproj" --no-restore -c Release -o /out/app /p:UseAppHost=false
RUN dotnet tool install dotnet-ef --tool-path /tools --version 10.0.14 \
    && /tools/dotnet-ef migrations bundle --project "${PROJECT}.csproj" --configuration Release --output /out/app/migrate

FROM mcr.microsoft.com/dotnet/aspnet:10.0

ARG PROJECT
ENV APP_DLL="${PROJECT}.dll" ASPNETCORE_HTTP_PORTS=8080
WORKDIR /app
COPY --from=build /out/app/ ./
USER $APP_UID
EXPOSE 8080
ENTRYPOINT ["/bin/sh", "-ec", "./migrate && exec dotnet \"$APP_DLL\""]
