#!/usr/bin/env bash
set -euo pipefail

echo "=== 1. Статус mariadb ==="
systemctl --no-pager -l status mariadb | head -n 12

echo ""
echo "=== 2. Права пользователя мониторинга ==="
DB_ROOT_PASS="123"
EXP_USER=$(mysql -u root -p"$DB_ROOT_PASS" -Nse "SELECT User FROM mysql.user WHERE User IN ('exporter','monuser','monitor') LIMIT 1;")
if [[ -n "$EXP_USER" ]]; then
  mysql -u root -p"$DB_ROOT_PASS" -e "SHOW GRANTS FOR '${EXP_USER}'@'localhost';"
else
  mysql -u root -p"$DB_ROOT_PASS" -e "SELECT User, Host, max_user_connections FROM mysql.user;"
fi

echo ""
echo "=== 3. Статус mysqld_exporter и метрики :9104/metrics ==="
systemctl --no-pager -l status mysqld_exporter | head -n 12
curl -s http://127.0.0.1:9104/metrics | grep '^mysql_' | head -n 8

echo ""
echo "=== 4. Статус цели mysql_db в Prometheus ==="
curl -s http://127.0.0.1:9090/api/v1/targets | python3 -c "
import sys, json
data = json.load(sys.stdin)
for t in data.get('data', {}).get('activeTargets', []):
    print(t.get('labels', {}).get('job'), t.get('scrapeUrl'), t.get('health'))
"
