#!/bin/bash
# =============================================================
#  server-deploy.sh — запускается прямо на Ubuntu сервере
#  Клонирует/обновляет код, собирает Docker образы, деплоит
#
#  Первый запуск:
#    sudo bash server-deploy.sh --first-deploy --domain trydev.tech
#
#  Обновление:
#    sudo bash server-deploy.sh
# =============================================================

set -euo pipefail

# ── Параметры ─────────────────────────────────────────────
DEPLOY_DIR="/opt/messenger"
DOMAIN="${DOMAIN:-trydev.tech}"
EMAIL_FROM="${EMAIL_FROM:-awernet@trydev.tech}"
APP_URL="${APP_URL:-https://$DOMAIN}"
FIRST_DEPLOY=false
SKIP_BUILD=false

for arg in "$@"; do
  case $arg in
    --first-deploy) FIRST_DEPLOY=true ;;
    --skip-build)   SKIP_BUILD=true   ;;
    --domain=*)     DOMAIN="${arg#*=}" ;;
    --email=*)      EMAIL_FROM="${arg#*=}" ;;
  esac
done

# ── Цвета ─────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; WHITE='\033[1;37m'; NC='\033[0m'

info()  { echo -e "${CYAN}  $1${NC}"; }
ok()    { echo -e "${GREEN}  ✓ $1${NC}"; }
warn()  { echo -e "${YELLOW}  ⚠ $1${NC}"; }
fail()  { echo -e "${RED}  ✗ $1${NC}"; exit 1; }
step()  { echo -e "\n${WHITE}── $1${NC}"; }

START_TIME=$(date +%s)

echo -e "${CYAN}"
echo "╔══════════════════════════════════════╗"
echo "║     Messenger Server Deploy          ║"
echo "╚══════════════════════════════════════╝"
echo -e "${NC}"
echo "  Директория : $DEPLOY_DIR"
echo "  Домен      : $DOMAIN"
echo "  Email от   : $EMAIL_FROM"
echo "  Время      : $(date '+%H:%M:%S')"

# ── 1. Установка зависимостей (первый деплой) ─────────────
if [ "$FIRST_DEPLOY" = true ]; then
  step "1/8  Установка Docker"

  apt-get update -qq
  apt-get install -y -qq \
      ca-certificates curl gnupg lsb-release unzip jq

  # Docker
  if ! command -v docker &>/dev/null; then
    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
        | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
    chmod a+r /etc/apt/keyrings/docker.gpg
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
        https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" \
        > /etc/apt/sources.list.d/docker.list
    apt-get update -qq
    apt-get install -y -qq docker-ce docker-ce-cli containerd.io docker-compose-plugin
    systemctl enable docker
    ok "Docker установлен"
  else
    ok "Docker уже установлен: $(docker --version)"
  fi
else
  step "1/8  Пропуск установки"
  ok "Используем существующий Docker"
fi

# ── 2. Подготовка директорий ──────────────────────────────
step "2/8  Подготовка директорий"

mkdir -p "$DEPLOY_DIR"/{logs,backups,data}
mkdir -p "$DEPLOY_DIR"/server
mkdir -p "$DEPLOY_DIR"/client
ok "Директории готовы: $DEPLOY_DIR"

# ── 3. Копирование проектных файлов ───────────────────────
# Ожидаем что messenger_phase1_v2.zip лежит рядом со скриптом,
# либо файлы уже скопированы через SCP в $DEPLOY_DIR
step "3/8  Распаковка исходников"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ZIP_FILE="$(ls "$SCRIPT_DIR"/../messenger_phase1*.zip 2>/dev/null | head -1 || true)"

if [ -n "$ZIP_FILE" ]; then
  info "Найден архив: $ZIP_FILE"
  unzip -q -o "$ZIP_FILE" -d /tmp/messenger_src
  cp -r /tmp/messenger_src/messenger/* "$DEPLOY_DIR/"
  rm -rf /tmp/messenger_src
  ok "Исходники распакованы"
else
  # Если архива нет — просто используем то что уже лежит в $DEPLOY_DIR
  warn "Архив не найден, используем существующие файлы в $DEPLOY_DIR"
fi

# ── 4. Конфигурация окружения ─────────────────────────────
step "4/8  Настройка конфигурации"

ENV_FILE="$DEPLOY_DIR/.env"

if [ ! -f "$ENV_FILE" ]; then
  info "Создаём .env файл..."
  # Генерируем случайные пароли
  POSTGRES_PASS=$(openssl rand -base64 24 | tr -dc 'a-zA-Z0-9' | head -c 20)
  REDIS_PASS=$(openssl rand -base64 24 | tr -dc 'a-zA-Z0-9' | head -c 20)
  JWT_KEY=$(openssl rand -base64 48 | tr -dc 'a-zA-Z0-9' | head -c 48)

  cat > "$ENV_FILE" << EOF
# Автосгенерировано $(date)
DOMAIN=$DOMAIN
APP_URL=$APP_URL
EMAIL_FROM=$EMAIL_FROM

# БД — не менять после первого запуска!
POSTGRES_PASSWORD=$POSTGRES_PASS
REDIS_PASSWORD=$REDIS_PASS

# JWT
JWT_KEY=$JWT_KEY
JWT_ISSUER=messenger-api
JWT_AUDIENCE=messenger-client

# Email (Postfix на localhost — без пароля)
EMAIL_HOST=localhost
EMAIL_PORT=25
EMAIL_FROM_NAME=Messenger
EMAIL_FROM_ADDRESS=$EMAIL_FROM

# CORS
ALLOWED_ORIGINS=$APP_URL,http://localhost:5173
EOF
  ok ".env создан с автогенерированными паролями"
  warn "Сохраните пароли из $ENV_FILE!"
else
  ok ".env уже существует (не перезаписываем)"
fi

# Экспортируем переменные
set -a; source "$ENV_FILE"; set +a

# ── 5. Обновление appsettings.Production.json ─────────────
step "5/8  Обновление appsettings.Production.json"

APPSETTINGS="$DEPLOY_DIR/server/src/Messenger.API/appsettings.Production.json"
# Если publish уже есть — обновляем там
APPSETTINGS_PUBLISH="$DEPLOY_DIR/server/publish/appsettings.Production.json"

write_appsettings() {
local FILE=$1
cat > "$FILE" << EOF
{
  "AllowedOrigins": "$ALLOWED_ORIGINS",

  "ConnectionStrings": {
    "Postgres": "Host=postgres;Port=5432;Database=messenger;Username=messenger;Password=$POSTGRES_PASSWORD",
    "Redis":    "redis:6379,password=$REDIS_PASSWORD"
  },

  "Cassandra": {
    "Hosts": "cassandra",
    "Port":  "9042"
  },

  "Elasticsearch": {
    "Uri": "http://elasticsearch:9200"
  },

  "Jwt": {
    "Key":                      "$JWT_KEY",
    "Issuer":                   "$JWT_ISSUER",
    "Audience":                 "$JWT_AUDIENCE",
    "AccessTokenExpiryMinutes": 15,
    "RefreshTokenExpiryDays":   30
  },

  "Email": {
    "Host":        "localhost",
    "Port":        25,
    "Domain":      "$DOMAIN",
    "FromName":    "Messenger",
    "FromAddress": "$EMAIL_FROM_ADDRESS"
  },

  "App": {
    "BaseUrl": "$APP_URL"
  },

  "Serilog": {
    "MinimumLevel": "Warning"
  }
}
EOF
}

[ -d "$(dirname $APPSETTINGS)" ]         && write_appsettings "$APPSETTINGS"         && ok "appsettings (src) обновлён"
[ -d "$(dirname $APPSETTINGS_PUBLISH)" ] && write_appsettings "$APPSETTINGS_PUBLISH" && ok "appsettings (publish) обновлён"

# ── 6. Обновление docker-compose с паролями ───────────────
step "6/8  Обновление docker-compose.yml"

# Подставляем реальные пароли в docker-compose
COMPOSE="$DEPLOY_DIR/docker-compose.yml"
if [ -f "$COMPOSE" ]; then
  # Redis пароль
  sed -i "s|redis-server --appendonly yes$|redis-server --appendonly yes --requirepass $REDIS_PASSWORD|g" "$COMPOSE"
  # Postgres пароль
  sed -i "s|messenger_pass|$POSTGRES_PASSWORD|g" "$COMPOSE"
  # JWT ключ
  sed -i "s|CHANGE_THIS_TO_A_VERY_LONG_SECRET_KEY_MIN_32_CHARS|$JWT_KEY|g" "$COMPOSE"
  ok "docker-compose.yml обновлён"
fi

# ── 7. Сборка и запуск ────────────────────────────────────
step "7/8  Docker build и запуск"

cd "$DEPLOY_DIR"

if [ "$SKIP_BUILD" = false ]; then
  if [ "$FIRST_DEPLOY" = true ]; then
    info "Первый запуск — поднимаем всё..."
    docker compose pull --quiet 2>/dev/null || true
    docker compose up -d --build
    ok "Все контейнеры запущены"
  else
    info "Обновление API и Web (БД не трогаем)..."
    docker compose up -d --build --no-deps api web
    ok "API и Web обновлены"
  fi
else
  warn "Сборка пропущена (--skip-build)"
fi

# ── 8. Проверка здоровья ──────────────────────────────────
step "8/8  Проверка работоспособности"

info "Ждём запуска контейнеров (45 сек)..."
sleep 45

# Статус контейнеров
echo ""
docker compose ps
echo ""

# Health check API
for i in 1 2 3; do
  HEALTH=$(curl -sf http://localhost:8080/health 2>/dev/null || echo "")
  if echo "$HEALTH" | grep -q "healthy"; then
    ok "API отвечает: $HEALTH"
    break
  fi
  [ $i -lt 3 ] && { warn "Попытка $i/3 — ждём ещё 15 сек..."; sleep 15; }
done

if ! echo "$HEALTH" | grep -q "healthy"; then
  warn "API не отвечает. Логи:"
  docker compose logs api --tail=40
fi

# Web check
WEB_CODE=$(curl -sf -o /dev/null -w '%{http_code}' http://localhost:80 2>/dev/null || echo "000")
[ "$WEB_CODE" = "200" ] && ok "Web клиент: HTTP 200" || warn "Web клиент: HTTP $WEB_CODE"

# PostgreSQL
docker compose exec -T postgres pg_isready -U messenger &>/dev/null \
    && ok "PostgreSQL: готов" || warn "PostgreSQL: не готов"

# Redis
docker compose exec -T redis redis-cli -a "$REDIS_PASSWORD" ping 2>/dev/null | grep -q PONG \
    && ok "Redis: PONG" || warn "Redis: не отвечает"

# ── Итог ──────────────────────────────────────────────────
END_TIME=$(date +%s)
ELAPSED=$((END_TIME - START_TIME))

echo ""
echo -e "${GREEN}╔══════════════════════════════════════╗${NC}"
echo -e "${GREEN}║        Деплой завершён!              ║${NC}"
echo -e "${GREEN}╚══════════════════════════════════════╝${NC}"
echo "  Время      : ${ELAPSED}с"
echo "  Web         : $APP_URL"
echo "  API Swagger : $APP_URL/swagger  (только в dev режиме)"
echo "  Логи API    : docker compose -f $DEPLOY_DIR/docker-compose.yml logs api -f"
echo "  .env файл   : $ENV_FILE"
echo ""
echo -e "${YELLOW}  Следующие шаги:${NC}"
echo "  1. Настройте DNS: A запись $DOMAIN → $(curl -sf ifconfig.me 2>/dev/null || echo 'ВАШ_IP')"
echo "  2. Настройте HTTPS: sudo certbot --nginx -d $DOMAIN"
echo "  3. Настройте Postfix: sudo bash $DEPLOY_DIR/scripts/setup-mail.sh $DOMAIN"
echo ""
