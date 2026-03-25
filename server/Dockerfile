# ── Build stage ───────────────────────────────────────────
FROM mcr.microsoft.com/dotnet/sdk:9.0 AS build
WORKDIR /src

COPY ["src/Messenger.API/Messenger.API.csproj",             "src/Messenger.API/"]
COPY ["src/Messenger.AuthService/Messenger.AuthService.csproj", "src/Messenger.AuthService/"]
COPY ["src/Messenger.ChatService/Messenger.ChatService.csproj", "src/Messenger.ChatService/"]
COPY ["src/Messenger.UserService/Messenger.UserService.csproj", "src/Messenger.UserService/"]
COPY ["src/Messenger.Shared/Messenger.Shared.csproj",       "src/Messenger.Shared/"]
COPY ["src/Messenger.Infrastructure/Messenger.Infrastructure.csproj", "src/Messenger.Infrastructure/"]

RUN dotnet restore "src/Messenger.API/Messenger.API.csproj"

COPY . .
WORKDIR "/src/src/Messenger.API"
RUN dotnet build "Messenger.API.csproj" -c Release -o /app/build
RUN dotnet publish "Messenger.API.csproj" -c Release -o /app/publish /p:UseAppHost=false
RUN if [ -f firebase-credentials.json ]; then cp firebase-credentials.json /app/publish/; fi

# ── Runtime stage ─────────────────────────────────────────
FROM mcr.microsoft.com/dotnet/aspnet:9.0 AS runtime
WORKDIR /app

RUN apt-get update && apt-get install -y curl && rm -rf /var/lib/apt/lists/*

COPY --from=build /app/publish .

EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=10s --retries=3 \
  CMD curl -f http://localhost:8080/health || exit 1

ENV ASPNETCORE_URLS=http://+:8080
ENV ASPNETCORE_ENVIRONMENT=Production

ENTRYPOINT ["dotnet", "Messenger.API.dll"]
