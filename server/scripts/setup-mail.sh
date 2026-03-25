#!/bin/bash
# =============================================================
#  Messenger — установка SMTP-сервера (Postfix + OpenDKIM)
#  Ubuntu 22.04 LTS
#  Запуск: sudo bash setup-mail.sh yourdomain.com
# =============================================================

set -e

DOMAIN=${1:-"yourdomain.com"}
HOSTNAME="mail.${DOMAIN}"
MAIL_USER="messenger"

echo "========================================"
echo " Настройка почтового сервера"
echo " Домен : $DOMAIN"
echo " Хост  : $HOSTNAME"
echo "========================================"

# ── 1. Обновление системы ────────────────────────────────
echo "[1/8] Обновление пакетов..."
apt-get update -qq

# ── 2. Установка пакетов ─────────────────────────────────
echo "[2/8] Установка Postfix, OpenDKIM..."
DEBIAN_FRONTEND=noninteractive apt-get install -y \
    postfix \
    postfix-policyd-spf-python \
    opendkim \
    opendkim-tools \
    mailutils \
    ca-certificates

# ── 3. Настройка Postfix ──────────────────────────────────
echo "[3/8] Настройка Postfix..."

cat > /etc/postfix/main.cf << EOF
# Основные параметры
myhostname = ${HOSTNAME}
mydomain = ${DOMAIN}
myorigin = \$mydomain
inet_interfaces = loopback-only
inet_protocols = ipv4
mydestination = localhost

# Ограничения (защита от спама и открытого релея)
smtpd_relay_restrictions = permit_mynetworks, permit_sasl_authenticated, reject_unauth_destination
mynetworks = 127.0.0.0/8

# TLS исходящий
smtp_tls_security_level = may
smtp_tls_CAfile = /etc/ssl/certs/ca-certificates.crt
smtp_tls_loglevel = 1

# Заголовки
smtp_header_checks = regexp:/etc/postfix/header_checks

# DKIM через milter
milter_default_action = accept
milter_protocol = 6
smtpd_milters = inet:localhost:8891
non_smtpd_milters = inet:localhost:8891

# Очередь
maximal_queue_lifetime = 1d
bounce_queue_lifetime = 1d

# Ограничения размера
message_size_limit = 10240000
EOF

# Заголовки — скрываем внутренний IP
cat > /etc/postfix/header_checks << EOF
/^Received:.*127\.0\.0\.1/     IGNORE
/^X-Originating-IP:/           IGNORE
EOF

postmap /etc/postfix/header_checks

# ── 4. Настройка OpenDKIM ──────────────────────────────────
echo "[4/8] Настройка OpenDKIM..."

mkdir -p /etc/opendkim/keys/${DOMAIN}

cat > /etc/opendkim.conf << EOF
Syslog              yes
SyslogSuccess       yes
LogWhy              yes
Canonicalization    relaxed/simple
Mode                sv
SubDomains          no
AutoRestart         yes
AutoRestartRate     10/1M
Background          yes
DNSTimeout          5
SignatureAlgorithm  rsa-sha256

Domain              ${DOMAIN}
Selector            mail
KeyFile             /etc/opendkim/keys/${DOMAIN}/mail.private

Socket              inet:8891@localhost
PidFile             /var/run/opendkim/opendkim.pid
UMask               002
UserID              opendkim:postfix

TrustAnchorFile     /usr/share/dns/root.key
EOF

# Генерация DKIM ключей
opendkim-genkey -s mail -d ${DOMAIN} -D /etc/opendkim/keys/${DOMAIN}
chown -R opendkim:opendkim /etc/opendkim/keys
chmod 640 /etc/opendkim/keys/${DOMAIN}/mail.private

# ── 5. Настройка групп и прав ─────────────────────────────
echo "[5/8] Настройка прав..."
usermod -aG opendkim postfix
mkdir -p /var/run/opendkim
chown opendkim:opendkim /var/run/opendkim

# ── 6. Перезапуск служб ───────────────────────────────────
echo "[6/8] Запуск служб..."
systemctl enable postfix opendkim
systemctl restart opendkim
sleep 2
systemctl restart postfix

# ── 7. Проверка ───────────────────────────────────────────
echo "[7/8] Проверка статуса..."
systemctl is-active postfix  && echo "✓ Postfix запущен"   || echo "✗ Postfix не запустился"
systemctl is-active opendkim && echo "✓ OpenDKIM запущен"  || echo "✗ OpenDKIM не запустился"

# ── 8. Вывод DNS записей ──────────────────────────────────
echo ""
echo "========================================"
echo " DNS ЗАПИСИ — добавьте в панели домена"
echo "========================================"
echo ""
echo "┌─ MX запись ─────────────────────────────────────────┐"
echo "│  Тип : MX"
echo "│  Имя : @  (или ${DOMAIN})"
echo "│  Значение: ${HOSTNAME}"
echo "│  Приоритет: 10"
echo "└─────────────────────────────────────────────────────┘"
echo ""
echo "┌─ A запись ──────────────────────────────────────────┐"
echo "│  Тип : A"
echo "│  Имя : mail"
echo "│  Значение: ВАШ_IP_СЕРВЕРА"
echo "└─────────────────────────────────────────────────────┘"
echo ""
echo "┌─ SPF запись ────────────────────────────────────────┐"
echo "│  Тип : TXT"
echo "│  Имя : @  (или ${DOMAIN})"
echo "│  Значение:"
echo "│  \"v=spf1 mx a:${HOSTNAME} ~all\""
echo "└─────────────────────────────────────────────────────┘"
echo ""
echo "┌─ DKIM запись ───────────────────────────────────────┐"
echo "│  Тип : TXT"
echo "│  Имя : mail._domainkey"
cat /etc/opendkim/keys/${DOMAIN}/mail.txt | sed 's/^/│  /'
echo "└─────────────────────────────────────────────────────┘"
echo ""
echo "┌─ DMARC запись ──────────────────────────────────────┐"
echo "│  Тип : TXT"
echo "│  Имя : _dmarc"
echo "│  Значение:"
echo "│  \"v=DMARC1; p=quarantine; rua=mailto:dmarc@${DOMAIN}; pct=100\""
echo "└─────────────────────────────────────────────────────┘"
echo ""
echo "┌─ PTR (Reverse DNS) ─────────────────────────────────┐"
echo "│  Настраивается у хостинг-провайдера (не в DNS)"
echo "│  ВАШ_IP → ${HOSTNAME}"
echo "└─────────────────────────────────────────────────────┘"
echo ""
echo "========================================"
echo " После добавления DNS записей:"
echo " 1. Подождите 5-60 минут (propagation)"
echo " 2. Проверьте: bash check-mail.sh ${DOMAIN}"
echo "========================================"
