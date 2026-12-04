#!/usr/bin/env bash
set -euo pipefail

echo "=== Часть 9: Нагрузочный тест MariaDB (mysqlslap) ==="
echo "Параметры: 4 одновременных соединения, 20 итераций, схема test, InnoDB."
echo "Откройте в браузере дашборд СУБД и дашборд 1860, затем нажмите Enter для старта нагрузки."
read -r

DB_ROOT_PASS="123"

mysql -u root -p"$DB_ROOT_PASS" -e "CREATE DATABASE IF NOT EXISTS test;"

mysqlslap \
  -u root \
  -p"$DB_ROOT_PASS" \
  --concurrency=4 \
  --iterations=20 \
  --create-schema=test \
  --engine=innodb \
  --query="SELECT 1+1;" \
  --number-of-queries=4000 \
  --verbose

echo ""
echo "Тест завершен! Сделайте скриншоты дашбордов «до» и «во время» нагрузки."
