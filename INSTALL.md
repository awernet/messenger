# Messenger — Инструкция по установке и запуску
## Фаза 1 MVP: Текстовые переписки + @-поиск

---

## СОДЕРЖАНИЕ

1. Требования
2. Разработка на Windows (локально)
3. Деплой на Ubuntu 22.04 (сервер)
4. Структура проекта
5. Переменные окружения
6. Частые ошибки

---

## 1. ТРЕБОВАНИЯ

### На Windows (разработка)

| Инструмент | Версия | Ссылка |
|---|---|---|
| .NET SDK | 10.0+ | https://dotnet.microsoft.com/download |
| Node.js | 20 LTS | https://nodejs.org |
| Docker Desktop | последняя | https://www.docker.com/products/docker-desktop |
| Git | любая | https://git-scm.com |
| Visual Studio 2022 | или VS Code | https://visualstudio.microsoft.com |

### На Ubuntu 22.04 (сервер)

- Docker Engine 24+
- Docker Compose v2
- Открытые порты: 80 (HTTP), 443 (HTTPS), 8080 (API при необходимости)
- Минимум 4 GB RAM (8 GB рекомендуется, т.к. Cassandra + Elasticsearch прожорливы)
- Минимум 20 GB диска

---

## 2. РАЗРАБОТКА НА WINDOWS

### 2.1 Установка зависимостей

```powershell
# Проверить .NET
dotnet --version   # должно быть 10.x

# Проверить Node
node --version     # должно быть 20.x
npm --version

# Проверить Docker Desktop (должен быть запущен)
docker --version
docker compose version
```

### 2.2 Клонирование / распаковка проекта

Распакуйте архив `messenger.zip` в удобную папку, например `C:\Projects\messenger`.

```
messenger/
├── server/          ← C# .NET 10 бэкенд
├── client/          ← React фронтенд
├── docker-compose.yml
└── INSTALL.md       ← этот файл
```

### 2.3 Запуск инфраструктуры через Docker Desktop

Откройте **PowerShell** или **Windows Terminal** в папке `C:\Projects\messenger`:

```powershell
# Запустить все базы данных (PostgreSQL, Redis, Cassandra, Elasticsearch)
# БЕЗ сборки самого приложения — только инфраструктура
docker compose up postgres redis cassandra elasticsearch -d
```

Подождите ~2 минуты пока Cassandra и Elasticsearch поднимутся.

Проверка:
```powershell
docker compose ps
# Все сервисы должны быть в состоянии "healthy" или "running"
```

### 2.4 Запуск бэкенда (C# API)

Откройте новый терминал:

```powershell
cd C:\Projects\messenger\server

# Восстановить пакеты
dotnet restore

# Применить миграции PostgreSQL
dotnet ef database update --project src\Messenger.Infrastructure --startup-project src\Messenger.API

# Запустить API в режиме разработки
dotnet run --project src\Messenger.API
```

API будет доступно по адресу: **http://localhost:8080**
Swagger документация: **http://localhost:8080/swagger**

### 2.5 Создание первой миграции (только при первом запуске или после изменений БД)

```powershell
cd C:\Projects\messenger\server

# Установить EF Core tools (один раз)
dotnet tool install --global dotnet-ef

# Создать миграцию
dotnet ef migrations add InitialCreate `
  --project src\Messenger.Infrastructure `
  --startup-project src\Messenger.API `
  --output-dir Data\Migrations

# Применить миграцию
dotnet ef database update `
  --project src\Messenger.Infrastructure `
  --startup-project src\Messenger.API
```

### 2.6 Запуск фронтенда (React)

Откройте ещё один терминал:

```powershell
cd C:\Projects\messenger\client

# Установить зависимости
npm install

# Запустить dev-сервер
npm run dev
```

Клиент будет доступен по адресу: **http://localhost:5173**

Vite автоматически проксирует `/api` и `/hubs` на `http://localhost:8080` — настроено в `vite.config.ts`.

### 2.7 Настройка Email (Gmail)

Для отправки писем с верификацией аккаунта:

1. Зайдите в Google Account → Security → 2-Step Verification → включить
2. Google Account → Security → App passwords → создать пароль для "Mail"
3. В `server/src/Messenger.API/appsettings.json` укажите:

```json
"Email": {
  "Host":        "smtp.gmail.com",
  "Port":        587,
  "Username":    "your-gmail@gmail.com",
  "Password":    "xxxx xxxx xxxx xxxx",
  "FromName":    "Messenger",
  "FromAddress": "your-gmail@gmail.com"
}
```

> Если не хотите настраивать email сейчас — аккаунт создастся, просто письмо не придёт. Email верификация опциональна для входа.

### 2.8 Работа в Visual Studio 2022

1. Открыть `server\Messenger.sln`
2. Убедиться что проект запуска — `Messenger.API`
3. В свойствах проекта → Debug → поставить порт `8080`
4. Нажать F5

---

## 3. ДЕПЛОЙ НА UBUNTU 22.04 (СЕРВЕР)

### 3.1 Установка Docker на Ubuntu

```bash
# Обновить систему
sudo apt update && sudo apt upgrade -y

# Установить необходимые пакеты
sudo apt install -y ca-certificates curl gnupg lsb-release

# Добавить GPG ключ Docker
sudo mkdir -p /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg

# Добавить репозиторий Docker
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
  https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

# Установить Docker
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin

# Добавить пользователя в группу docker (без sudo)
sudo usermod -aG docker $USER
newgrp docker

# Проверка
docker --version
docker compose version
```

### 3.2 Подготовка проекта на сервере

```bash
# Создать директорию
mkdir -p /opt/messenger
cd /opt/messenger

# Передать архив с Windows (через SCP):
# На Windows:
# scp messenger.zip user@your-server-ip:/opt/messenger/

# На сервере распаковать:
sudo apt install -y unzip
unzip messenger.zip
```

### 3.3 Настройка переменных окружения

```bash
cd /opt/messenger

# Создать файл окружения
nano .env
```

Содержимое `.env`:

```env
# Email для отправки писем верификации
EMAIL_USERNAME=your-gmail@gmail.com
EMAIL_PASSWORD=xxxx xxxx xxxx xxxx

# JWT секрет — сгенерируйте случайную строку минимум 32 символа
JWT_KEY=замените_на_случайную_строку_минимум_32_символа_здесь

# Домен вашего сервера (для CORS)
ALLOWED_ORIGINS=https://yourdomain.com

# Пароль PostgreSQL
POSTGRES_PASSWORD=сложный_пароль_здесь

# Пароль Redis
REDIS_PASSWORD=сложный_пароль_здесь
```

### 3.4 Изменение паролей в docker-compose.yml

```bash
# Открыть и отредактировать docker-compose.yml
nano docker-compose.yml
```

Найдите и замените:
- `messenger_pass` → ваш сложный пароль PostgreSQL
- В строке Redis добавьте: `command: redis-server --appendonly yes --requirepass ВАШ_ПАРОЛЬ`
- `CHANGE_THIS_TO_A_VERY_LONG_SECRET_KEY_MIN_32_CHARS` → ваш JWT ключ

### 3.5 Сборка и запуск

```bash
cd /opt/messenger

# Сборка образов (первый раз занимает 5-10 минут)
docker compose build

# Запуск всех сервисов
docker compose up -d

# Следить за логами
docker compose logs -f api

# Проверить статус
docker compose ps
```

### 3.6 Проверка работоспособности

```bash
# Health check API
curl http://localhost:8080/health
# Ответ: {"status":"healthy","version":"1.0.0","time":"..."}

# Проверить PostgreSQL
docker compose exec postgres psql -U messenger -c "\dt"

# Проверить Redis
docker compose exec redis redis-cli ping
# Ответ: PONG

# Проверить Elasticsearch
curl http://localhost:9200/_cluster/health
# Должно быть "status":"green" или "yellow"
```

### 3.7 Настройка Nginx как reverse proxy (опционально, для домена + HTTPS)

```bash
sudo apt install -y nginx certbot python3-certbot-nginx

# Создать конфиг
sudo nano /etc/nginx/sites-available/messenger
```

```nginx
server {
    listen 80;
    server_name yourdomain.com;

    location / {
        proxy_pass http://localhost:80;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }

    location /api/ {
        proxy_pass http://localhost:8080;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }

    location /hubs/ {
        proxy_pass http://localhost:8080;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_read_timeout 86400;
    }
}
```

```bash
# Включить сайт
sudo ln -s /etc/nginx/sites-available/messenger /etc/nginx/sites-enabled/
sudo nginx -t
sudo systemctl reload nginx

# Получить SSL сертификат
sudo certbot --nginx -d yourdomain.com
```

### 3.8 Автозапуск при перезагрузке

```bash
# Docker сервисы поднимутся автоматически (restart: unless-stopped)
# Но убедитесь что Docker стартует при загрузке:
sudo systemctl enable docker
```

### 3.9 Обновление приложения

```bash
cd /opt/messenger

# Загрузить новую версию (scp или git pull)
# Пересобрать только API и web:
docker compose up -d --build api web

# Применить новые миграции (если были изменения БД)
docker compose exec api dotnet ef database update
```

---

## 4. СТРУКТУРА ПРОЕКТА

```
messenger/
│
├── server/                          ← Бэкенд C# .NET 10
│   ├── Messenger.sln
│   └── src/
│       ├── Messenger.API/           ← ASP.NET Core: контроллеры, SignalR Hub, Program.cs
│       │   ├── Controllers/
│       │   │   ├── AuthController.cs    (POST /api/auth/register, /login, /refresh, /logout)
│       │   │   ├── ChatsController.cs   (GET /api/chats, POST /api/chats/direct, etc.)
│       │   │   ├── UsersController.cs   (GET /api/users/me, /api/users/@username, /api/users/search)
│       │   │   └── HealthController.cs  (GET /health)
│       │   ├── Hubs/
│       │   │   └── ChatHub.cs           (WebSocket: SendMessage, MarkRead, StartTyping)
│       │   ├── appsettings.json
│       │   ├── appsettings.Production.json
│       │   └── Program.cs
│       │
│       ├── Messenger.AuthService/   ← Регистрация, JWT, верификация email
│       ├── Messenger.ChatService/   ← Создание чатов, отправка сообщений
│       ├── Messenger.UserService/   ← Профили, @поиск, онлайн-статус
│       ├── Messenger.Infrastructure/ ← PostgreSQL DbContext, Redis, Cassandra, Elasticsearch
│       └── Messenger.Shared/        ← Общие DTO, константы
│
├── client/                          ← Фронтенд React + TypeScript
│   ├── src/
│   │   ├── pages/
│   │   │   ├── LoginPage.tsx
│   │   │   ├── RegisterPage.tsx
│   │   │   ├── ChatPage.tsx
│   │   │   └── VerifyEmailPage.tsx
│   │   ├── components/
│   │   │   ├── Chat/
│   │   │   │   ├── Sidebar.tsx      (список чатов)
│   │   │   │   ├── ChatWindow.tsx   (заголовок + контент)
│   │   │   │   ├── MessageList.tsx  (история сообщений)
│   │   │   │   └── MessageInput.tsx (поле ввода + индикатор печати)
│   │   │   └── User/
│   │   │       └── UserSearch.tsx   (модальный поиск по @нику)
│   │   ├── store/
│   │   │   ├── authStore.ts         (Zustand: авторизация)
│   │   │   └── chatStore.ts         (Zustand: чаты и сообщения)
│   │   ├── services/
│   │   │   ├── api.ts               (Axios + автообновление токена)
│   │   │   └── hub.ts               (SignalR WebSocket клиент)
│   │   ├── types/index.ts
│   │   └── App.tsx
│   ├── nginx.conf
│   ├── Dockerfile
│   └── package.json
│
├── docker-compose.yml               ← Вся инфраструктура одной командой
└── INSTALL.md                       ← Этот файл
```

---

## 5. ПЕРЕМЕННЫЕ ОКРУЖЕНИЯ

| Переменная | Описание | По умолчанию |
|---|---|---|
| `ConnectionStrings__Postgres` | Строка подключения PostgreSQL | `Host=localhost;...` |
| `ConnectionStrings__Redis` | Строка подключения Redis | `localhost:6379` |
| `Cassandra__Hosts` | IP-адреса узлов Cassandra (через запятую) | `localhost` |
| `Elasticsearch__Uri` | URI Elasticsearch | `http://localhost:9200` |
| `Jwt__Key` | Секретный ключ JWT (мин. 32 символа) | — обязательно поменять — |
| `Jwt__Issuer` | Издатель JWT | `messenger-api` |
| `Jwt__Audience` | Аудитория JWT | `messenger-client` |
| `Email__Host` | SMTP хост | `smtp.gmail.com` |
| `Email__Port` | SMTP порт | `587` |
| `Email__Username` | SMTP логин | — |
| `Email__Password` | SMTP пароль / App Password | — |
| `AllowedOrigins` | CORS: разрешённые домены (через запятую) | `http://localhost:5173` |

---

## 6. API ENDPOINTS (краткий справочник)

### Auth
```
POST /api/auth/register          { email, password, username, displayName }
POST /api/auth/login             { email, password }
POST /api/auth/refresh           { refreshToken }
POST /api/auth/logout            { refreshToken }          🔒
GET  /api/auth/verify-email?token=...
POST /api/auth/resend-verification { email }
```

### Users
```
GET  /api/users/me               текущий пользователь      🔒
GET  /api/users/{id}             по ID                     🔒
GET  /api/users/@{username}      по @нику                  🔒
GET  /api/users/search?q=@aw     поиск                     🔒
PUT  /api/users/me               обновить профиль          🔒
```

### Chats
```
GET  /api/chats                  список чатов              🔒
POST /api/chats/direct           { targetUserId }          🔒
GET  /api/chats/{id}/messages    история (limit, before)   🔒
POST /api/chats/{id}/messages/{msgId}/read                 🔒
```

### WebSocket (SignalR) — /hubs/chat
```
→ SendMessage     { chatId, content }
→ MarkRead        chatId, messageId
→ StartTyping     chatId
→ StopTyping      chatId
→ JoinChat        chatId

← ReceiveMessage  MessageDto
← MessageRead     { chatId, messageId, userId }
← UserOnline      userId
← UserOffline     userId
← TypingStarted   userId, chatId
← TypingStopped   userId, chatId
```

---

## 7. ЧАСТЫЕ ОШИБКИ

### "Cannot connect to PostgreSQL"
- Убедитесь что `docker compose up postgres -d` выполнен
- Проверьте: `docker compose ps` — postgres должен быть healthy
- Подождите ~30 секунд после старта контейнера

### "Cassandra not ready"
- Cassandra стартует ~60 секунд. Подождите и попробуйте снова.
- `docker compose logs cassandra` — проверить статус

### "dotnet-ef not found"
```powershell
dotnet tool install --global dotnet-ef
# Перезапустить терминал
```

### "npm: ENOENT"
- Убедитесь что выполняете `npm install` в папке `client/`

### Порт занят (Windows)
```powershell
# Найти что занимает порт 8080
netstat -ano | findstr :8080
# Завершить процесс по PID
taskkill /PID <PID> /F
```

### CORS ошибки в браузере
- В `appsettings.json` добавьте ваш адрес в `AllowedOrigins`
- При разработке Vite проксирует запросы — CORS не должен мешать

### Elasticsearch занимает много RAM
В `docker-compose.yml` уже ограничено до 512 MB:
```yaml
ES_JAVA_OPTS: "-Xms512m -Xmx512m"
```
Для сервера с 4 GB RAM можно уменьшить до 256m.

---

## БЫСТРЫЙ СТАРТ (шпаргалка)

### Windows — первый запуск:
```powershell
cd messenger
docker compose up postgres redis cassandra elasticsearch -d
# подождать 2 минуты
cd server && dotnet restore && dotnet run --project src\Messenger.API
# в другом терминале:
cd client && npm install && npm run dev
# открыть http://localhost:5173
```

### Ubuntu — деплой:
```bash
cd /opt/messenger
cp .env.example .env && nano .env   # заполнить секреты
docker compose up -d --build
curl http://localhost:8080/health   # проверка
```
