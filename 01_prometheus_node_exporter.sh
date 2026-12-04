#!/usr/bin/env bash
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Запустите скрипт с правами root: sudo bash $0"
  exit 1
fi

echo "=== Часть 1: Установка Prometheus ==="
dnf install -y golang-github-prometheus
systemctl enable --now prometheus

echo "=== Часть 2: Установка Node Exporter ==="
if ! id nodeusr &>/dev/null; then
  useradd -rs /bin/false nodeusr
fi
dnf install -y prometheus-node_exporter
systemctl enable --now node_exporter

echo "=== Часть 3: Настройка scrape_configs (цель node_1) ==="
PROM_CFG="/etc/prometheus/prometheus.yml"
cp -a "$PROM_CFG" "${PROM_CFG}.bak.$(date +%s)"

if ! grep -q "job_name: 'node_1'" "$PROM_CFG" && ! grep -q 'job_name: "node_1"' "$PROM_CFG"; then
  cat >> "$PROM_CFG" << 'EOF'

  - job_name: 'node_1'
    static_configs:
      - targets: ['127.0.0.1:9100']
EOF
fi

systemctl restart prometheus
sleep 2

echo ""
echo "=== Проверка служб ==="
systemctl --no-pager -l status prometheus | head -n 15
echo "---"
systemctl --no-pager -l status node_exporter | head -n 15

echo ""
echo "=== Данные для отчета (Часть 2) ==="
METRICS_COUNT=$(curl -s http://127.0.0.1:9100/metrics | wc -l)
echo "Число строк на http://127.0.0.1:9100/metrics: $METRICS_COUNT"
echo "Примеры метрик:"
curl -s http://127.0.0.1:9100/metrics | grep -E '^(node_cpu_seconds_total|node_memory_MemAvailable_bytes|node_memory_MemTotal_bytes|node_load1|node_boot_time_seconds)' | head -n 5

echo ""
echo "=================================================================="
echo "КОНТРОЛЬНАЯ ТОЧКА (Части 1-3). Сделайте скриншоты с Proxmox и ВМ:"
echo "1. Статус службы prometheus: active (running) (видно выше)"
echo "2. В браузере ВМ: http://127.0.0.1:9090/graph"
echo "3. В браузере ВМ: http://127.0.0.1:9100/metrics"
echo "4. В браузере ВМ: http://127.0.0.1:9090/targets (цель node_1 в состоянии UP)"
echo "=================================================================="
