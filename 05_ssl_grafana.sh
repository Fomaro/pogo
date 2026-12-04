#!/usr/bin/env bash
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Запустите скрипт с правами root: sudo bash $0"
  exit 1
fi

echo "=== Часть 10: Подготовка /etc/hosts ==="
if ! grep -qE '^127\.0\.0\.1\s+.*\bredsite\.ru\b' /etc/hosts; then
  echo "127.0.0.1 redsite.ru" >> /etc/hosts
fi

WORK_DIR="/home/${SUDO_USER:-root}/ssl_redsite"
mkdir -p "$WORK_DIR"
cd "$WORK_DIR"

echo "=== Генерация корневого и доменного сертификатов для redsite.ru ==="
echo "Сейчас OpenSSL запросит пароль для корневого закрытого ключа (запомните его, он понадобится 2 раза)."
openssl genrsa -aes128 -out rootCA.key 2048

openssl req -x509 -new -nodes -key rootCA.key -sha256 -days 365 -out rootCA.crt \
  -subj "/C=RU/ST=Murom/L=Murom/O=RS/CN=redsite.ru/emailAddress=admin@redsite.ru"

echo "00" > rootCA.srl

cat > v3.ext << 'EOF'
authorityKeyIdentifier=keyid,issuer
basicConstraints=CA:FALSE
keyUsage = digitalSignature, nonRepudiation, keyEncipherment, dataEncipherment
subjectAltName = @alt_names

[alt_names]
DNS.1 = redsite.ru
EOF

openssl genrsa -out redsite.ru.key 2048
openssl req -new -key redsite.ru.key -out redsite.ru.csr \
  -subj "/C=RU/ST=Murom/L=Murom/O=RS/CN=redsite.ru/emailAddress=admin@redsite.ru"

echo "Введите пароль от rootCA.key для подписи сертификата домена:"
openssl x509 -req -in redsite.ru.csr -CA rootCA.crt -CAkey rootCA.key -CAserial rootCA.srl \
  -out redsite.ru.crt -days 365 -sha256 -extfile v3.ext

echo "=== Установка сертификатов в систему и хранилище доверия РЕД ОС ==="
mkdir -p /etc/ssl/certs /etc/ssl/private /etc/pki/ca-trust/source/anchors
cp rootCA.crt redsite.ru.crt /etc/ssl/certs/
cp redsite.ru.key /etc/ssl/private/
chmod 600 /etc/ssl/private/redsite.ru.key

cp rootCA.crt redsite.ru.crt /etc/pki/ca-trust/source/anchors/
update-ca-trust

echo "=== Настройка SSL для Grafana ==="
mkdir -p /etc/grafana/ssl
cp redsite.ru.crt /etc/grafana/ssl/redsite.ru.crt
cp redsite.ru.key /etc/grafana/ssl/redsite.ru.key
chown -R grafana:grafana /etc/grafana/ssl
chmod 750 /etc/grafana/ssl
chmod 640 /etc/grafana/ssl/redsite.ru.crt
chmod 400 /etc/grafana/ssl/redsite.ru.key

if command -v restorecon &>/dev/null; then
  restorecon -Rv /etc/grafana/ssl || true
fi

GRAFANA_INI="/etc/grafana/grafana.ini"
cp -a "$GRAFANA_INI" "${GRAFANA_INI}.bak.$(date +%s)"

python3 - << 'PYEOF'
from pathlib import Path
import re

p = Path('/etc/grafana/grafana.ini')
text = p.read_text(encoding='utf-8')

def set_kv(block, key, val):
    pat = re.compile(rf'^[;#\s]*{re.escape(key)}\s*=.*$', re.MULTILINE)
    if pat.search(block):
        return pat.sub(f'{key} = {val}', block, count=1)
    return block + f'\n{key} = {val}\n'

m = re.search(r'(?ms)^\[server\]\s*$.*?(?=^\[|\Z)', text)
if m:
    blk = m.group(0)
    blk = set_kv(blk, 'protocol', 'https')
    blk = set_kv(blk, 'http_port', '3000')
    blk = set_kv(blk, 'cert_file', '/etc/grafana/ssl/redsite.ru.crt')
    blk = set_kv(blk, 'cert_key', '/etc/grafana/ssl/redsite.ru.key')
    text = text[:m.start()] + blk + text[m.end():]
else:
    text += "\n[server]\nprotocol = https\nhttp_port = 3000\ncert_file = /etc/grafana/ssl/redsite.ru.crt\ncert_key = /etc/grafana/ssl/redsite.ru.key\n"

p.write_text(text, encoding='utf-8')
PYEOF

systemctl restart grafana-server
sleep 2
systemctl --no-pager -l status grafana-server | head -n 15

echo ""
echo "=================================================================="
echo "КОНТРОЛЬНАЯ ТОЧКА (Часть 10). Сделайте скриншоты с Proxmox и ВМ:"
echo "1. В браузере ВМ (перезапустите браузер после update-ca-trust!):"
echo "   - https://redsite.ru:3000 (значок замка без предупреждения)"
echo "   - http://127.0.0.1:3000 (отказ соединения)"
echo "   - https://127.0.0.1:3000 (предупреждение о несоответствии имени)"
echo "2. http://127.0.0.1:9090/targets (цели node_1 и mysql_db в состоянии UP)"
echo "3. Нагрузка на Grafana в терминале:"
echo "   while true; do curl -s -o /dev/null https://redsite.ru:3000; done"
echo "   (сравните curl с -k и без, снимите скриншот дашборда 1860 и панели node_netstat_Tcp_CurrEstab)"
echo "=================================================================="
