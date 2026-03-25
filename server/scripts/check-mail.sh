#!/bin/bash
# =============================================================
#  Проверка почтового сервера после настройки DNS
#  Запуск: bash check-mail.sh yourdomain.com
# =============================================================

DOMAIN=${1:-"yourdomain.com"}
HOSTNAME="mail.${DOMAIN}"
OK=0; WARN=0; FAIL=0

pass()  { echo "  ✓ $1"; ((OK++));   }
warn()  { echo "  ⚠ $1"; ((WARN++)); }
fail()  { echo "  ✗ $1"; ((FAIL++)); }

echo "========================================"
echo " Проверка DNS и почтового сервера"
echo " Домен: $DOMAIN"
echo "========================================"

echo ""
echo "── Службы ───────────────────────────────"
systemctl is-active --quiet postfix  && pass "Postfix запущен"  || fail "Postfix не запущен"
systemctl is-active --quiet opendkim && pass "OpenDKIM запущен" || fail "OpenDKIM не запущен"

echo ""
echo "── DNS записи ───────────────────────────"

# MX
MX=$(dig +short MX ${DOMAIN} 2>/dev/null)
[ -n "$MX" ] && pass "MX: $MX" || fail "MX запись не найдена"

# A для mail
MAIL_IP=$(dig +short A ${HOSTNAME} 2>/dev/null)
[ -n "$MAIL_IP" ] && pass "A (mail): $MAIL_IP" || fail "A запись mail.${DOMAIN} не найдена"

# SPF
SPF=$(dig +short TXT ${DOMAIN} 2>/dev/null | grep spf)
[ -n "$SPF" ] && pass "SPF: $SPF" || fail "SPF TXT запись не найдена"

# DKIM
DKIM=$(dig +short TXT mail._domainkey.${DOMAIN} 2>/dev/null)
[ -n "$DKIM" ] && pass "DKIM: найдена" || fail "DKIM TXT запись не найдена"

# DMARC
DMARC=$(dig +short TXT _dmarc.${DOMAIN} 2>/dev/null)
[ -n "$DMARC" ] && pass "DMARC: $DMARC" || fail "DMARC TXT запись не найдена"

# PTR
if [ -n "$MAIL_IP" ]; then
  PTR=$(dig +short -x ${MAIL_IP} 2>/dev/null)
  [ -n "$PTR" ] && pass "PTR (reverse DNS): $PTR" || warn "PTR не настроен (настраивается у хостера)"
fi

echo ""
echo "── Тест отправки ────────────────────────"
if command -v sendmail &>/dev/null; then
  echo "Отправляю тестовое письмо на test@gmail.com..."
  echo "Subject: Messenger SMTP Test
From: noreply@${DOMAIN}
To: test@gmail.com

Это тестовое письмо от ${DOMAIN}" | sendmail -f noreply@${DOMAIN} test@gmail.com 2>/dev/null \
    && pass "Письмо поставлено в очередь" \
    || warn "Ошибка отправки (проверьте: journalctl -u postfix -n 20)"
fi

echo ""
echo "── Очередь Postfix ──────────────────────"
QUEUE=$(mailq 2>/dev/null | tail -1)
echo "  $QUEUE"

echo ""
echo "========================================"
echo " Итог: ✓ $OK   ⚠ $WARN   ✗ $FAIL"
[ $FAIL -eq 0 ] && echo " Всё настроено корректно!" || echo " Исправьте ошибки выше."
echo "========================================"
echo ""
echo " Полная проверка доставляемости:"
echo " https://www.mail-tester.com"
echo " https://mxtoolbox.com/SuperTool.aspx"
