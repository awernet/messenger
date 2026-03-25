#!/bin/bash
# =============================================================
#  setup-ssl.sh — получение SSL сертификата Let's Encrypt
#  Запуск: sudo bash setup-ssl.sh
# =============================================================
set -e

DOMAIN="chat.trydev.tech"
EMAIL="awernet@trydev.tech"
DEPLOY_DIR="/opt/messenger"

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; CYAN='\033[0;36m'; NC='\033[0m'
ok()   { echo -e "${GREEN}  ok  $1${NC}"; }
info() { echo -e "${CYAN}  ..  $1${NC}"; }
warn() { echo -e "${YELLOW}  !!  $1${NC}"; }
fail() { echo -e "${RED}  ERR $1${NC}"; exit 1; }

echo ""
echo "======================================"
echo "  SSL setup for $DOMAIN"
echo "======================================"
echo ""

# 1. Проверка что домен смотрит на этот сервер
info "Checking domain DNS..."
SERVER_IP=$(curl -sf https://ifconfig.me 2>/dev/null || curl -sf https://api.ipify.org)
DOMAIN_IP=$(dig +short $DOMAIN 2>/dev/null | tail -1)

if [ "$SERVER_IP" != "$DOMAIN_IP" ]; then
    warn "Domain $DOMAIN points to $DOMAIN_IP but this server is $SERVER_IP"
    warn "Make sure DNS is configured before running certbot"
    read -p "Continue anyway? (y/N): " cont
    [ "$cont" != "y" ] && exit 1
else
    ok "Domain $DOMAIN -> $SERVER_IP (correct)"
fi

# 2. Установка certbot
info "Installing certbot..."
apt-get update -qq
apt-get install -y -qq certbot

# 3. Создать папку для ACME challenge
mkdir -p /var/www/certbot

# 4. Поднять временный HTTP на порту 80 если web контейнер не запущен
WEB_RUNNING=$(docker ps --filter "name=messenger-web" --format "{{.Names}}" 2>/dev/null || echo "")

if [ -z "$WEB_RUNNING" ]; then
    info "Starting temporary HTTP server for domain verification..."
    docker run -d --name certbot-temp \
        -p 80:80 \
        -v /var/www/certbot:/usr/share/nginx/html/.well-known/acme-challenge \
        nginx:alpine 2>/dev/null || true
    STARTED_TEMP=true
else
    STARTED_TEMP=false
    ok "messenger-web is running, using it for verification"
fi

# 5. Получить сертификат
info "Requesting certificate from Let's Encrypt..."
certbot certonly \
    --webroot \
    --webroot-path /var/www/certbot \
    --email "$EMAIL" \
    --agree-tos \
    --no-eff-email \
    -d "$DOMAIN"

# 6. Убрать временный контейнер
if [ "$STARTED_TEMP" = true ]; then
    docker stop certbot-temp 2>/dev/null && docker rm certbot-temp 2>/dev/null || true
fi

# 7. Проверка
if [ -f "/etc/letsencrypt/live/$DOMAIN/fullchain.pem" ]; then
    ok "Certificate obtained!"
    EXPIRY=$(openssl x509 -enddate -noout -in /etc/letsencrypt/live/$DOMAIN/fullchain.pem | cut -d= -f2)
    ok "Expires: $EXPIRY"
else
    fail "Certificate not found after certbot run"
fi

# 8. Автообновление (cron)
info "Setting up auto-renewal..."
(crontab -l 2>/dev/null; echo "0 3 * * * certbot renew --quiet && docker compose -f $DEPLOY_DIR/docker-compose.yml restart web") | crontab -
ok "Auto-renewal scheduled (daily at 3:00 AM)"

# 9. Перезапуск web с новым сертификатом
if [ -d "$DEPLOY_DIR" ]; then
    info "Restarting web container..."
    docker compose -f "$DEPLOY_DIR/docker-compose.yml" restart web 2>/dev/null && ok "Web restarted" || warn "Could not restart web (run deploy first)"
fi

echo ""
echo "======================================"
echo "  Done!"
echo "  Site: https://$DOMAIN"
echo "======================================"
echo ""
