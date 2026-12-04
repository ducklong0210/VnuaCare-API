# ============================================================================
# Stage 1: Build & Publish VnuaCare-API (.NET 11)
# ============================================================================
FROM mcr.microsoft.com/dotnet/sdk:11.0 AS build
WORKDIR /src

# Copy global.json và các file .csproj trước để tận dụng Docker layer cache khi restore
COPY ["global.json", "./"]
COPY ["VnuaCare.API/VnuaCare.API.csproj", "VnuaCare.API/"]
COPY ["VnuaCare.Business/VnuaCare.Business.csproj", "VnuaCare.Business/"]
COPY ["VnuaCare.Data/VnuaCare.Data.csproj", "VnuaCare.Data/"]
COPY ["VnuaCare.Infrastructure/VnuaCare.Infrastructure.csproj", "VnuaCare.Infrastructure/"]
COPY ["VnuaCare.Shared/VnuaCare.Shared.csproj", "VnuaCare.Shared/"]

RUN dotnet restore "VnuaCare.API/VnuaCare.API.csproj"

# Copy toàn bộ source code và publish bản Release
COPY . .
RUN dotnet publish "VnuaCare.API/VnuaCare.API.csproj" \
    -c Release \
    -o /app/publish \
    --no-restore

# ============================================================================
# Stage 2: Runtime (.NET 11 ASP.NET Core)
# ============================================================================
FROM mcr.microsoft.com/dotnet/aspnet:11.0 AS final
WORKDIR /app

# Cài thư viện font cho QuestPDF (xuất PDF tiếng Việt) và curl cho healthcheck
USER root
RUN apt-get update && apt-get install -y --no-install-recommends \
        libfontconfig1 \
        fonts-dejavu-core \
        curl \
    && rm -rf /var/lib/apt/lists/*

COPY --from=build /app/publish .
RUN chown -R $APP_UID:$APP_UID /app

USER $APP_UID

ENV ASPNETCORE_ENVIRONMENT=Production \
    ASPNETCORE_HTTP_PORTS=5049

EXPOSE 5049

ENTRYPOINT ["dotnet", "VnuaCare.API.dll"]
