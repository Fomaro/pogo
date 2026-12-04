#!/usr/bin/env bash
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Запустите скрипт с правами root: sudo bash $0"
  exit 1
fi

echo "=== Часть 4: Установка Grafana ==="
dnf install -y grafana
systemctl enable --now grafana-server
sleep 2

systemctl --no-pager -l status grafana-server | head -n 15

echo ""
echo "=================================================================="
echo "ДАЛЕЕ В БРАУЗЕРЕ ВМ (Части 5-7):"
echo "1. Откройте http://127.0.0.1:3000 (логин admin / пароль admin -> смените пароль)"
echo "2. Home -> Connections -> Data Sources -> Add data source -> Prometheus"
echo "   URL: http://127.0.0.1:9090 -> Save & Test (сделайте скриншот!)"
echo "3. Home -> Dashboards -> New -> Import -> ID 1860 (или файл node-exporter-full_rev27.json)"
echo "   Выберите источник Prometheus -> Import (скриншот дашборда 1860 с данными!)"
echo "4. Создайте дашборд 'Учебный стенд' с 3 панелями (Time series):"
echo "   - Занятость ЦП (%):"
echo "     100 - (avg(rate(node_cpu_seconds_total{mode=\"idle\"}[5m])) * 100)"
echo "   - Свободная доля доступной памяти (%):"
echo "     (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes) * 100"
echo "   - Скорость чтения с диска (байт/с):"
echo "     sum(rate(node_disk_read_bytes_total[5m]))"
echo "=================================================================="
