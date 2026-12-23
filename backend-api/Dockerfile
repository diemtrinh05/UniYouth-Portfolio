FROM mcr.microsoft.com/dotnet/sdk:8.0-bookworm-slim AS sdk
WORKDIR /src

FROM sdk AS api-build
COPY UniYouth.Api/UniYouth.Api.csproj UniYouth.Api/
RUN dotnet restore UniYouth.Api/UniYouth.Api.csproj
COPY UniYouth.Api/ UniYouth.Api/
RUN dotnet publish UniYouth.Api/UniYouth.Api.csproj -c Release --no-restore -o /out

FROM sdk AS init-build
COPY docker/DbInit.csproj docker/
RUN dotnet restore docker/DbInit.csproj
COPY docker/ docker/
RUN dotnet publish docker/DbInit.csproj -c Release --no-restore -o /out

FROM mcr.microsoft.com/dotnet/aspnet:8.0-bookworm-slim AS db-init
WORKDIR /app
COPY --from=init-build /out/ ./
COPY DatabaseScripts/20261217_Add_AttendanceCorrections.sql /app/attendance-corrections.sql
USER app
ENTRYPOINT ["dotnet", "DbInit.dll"]

FROM mcr.microsoft.com/dotnet/aspnet:8.0-bookworm-slim AS backend-api
WORKDIR /app
COPY --from=api-build /out/ ./
RUN install -d -o app -g app /app/wwwroot/uploads /app/private-uploads
USER app
EXPOSE 8080
ENTRYPOINT ["dotnet", "UniYouth.Api.dll"]
