#!/usr/bin/env bash
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Запустите скрипт с правами root: sudo bash $0"
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "=== Часть 8 (Вариант Б): Установка MariaDB ==="
dnf install -y mariadb-server
systemctl enable --now mariadb

echo ""
echo "Сейчас запустится mysql_secure_installation."
echo "Установите пароль root MariaDB: 123 (на остальные вопросы можно отвечать по умолчанию: Enter / Y)."
mysql_secure_installation

DB_ROOT_PASS="123"
EXP_PASS="MonPass1"

echo "=== Создание пользователя мониторинга с минимальными правами (MAX_USER_CONNECTIONS 3) ==="
mysql -u root -p"$DB_ROOT_PASS" << EOF
CREATE USER IF NOT EXISTS 'exporter'@'localhost' IDENTIFIED BY '${EXP_PASS}' WITH MAX_USER_CONNECTIONS 3;
ALTER USER 'exporter'@'localhost' IDENTIFIED BY '${EXP_PASS}' WITH MAX_USER_CONNECTIONS 3;
GRANT PROCESS, REPLICATION CLIENT, SELECT ON *.* TO 'exporter'@'localhost';
FLUSH PRIVILEGES;
EOF

echo "=== Проверка прав пользователя мониторинга ==="
mysql -u root -p"$DB_ROOT_PASS" -e "SHOW GRANTS FOR 'exporter'@'localhost';"

echo "=== Установка mysqld_exporter ==="
ARCH_RAW=$(uname -m)
case "$ARCH_RAW" in
  x86_64) ARCH="amd64" ;;
  aarch64) ARCH="arm64" ;;
  *) echo "Неподдерживаемая архитектура: $ARCH_RAW"; exit 1 ;;
esac

if ! id mysqld_exp &>/dev/null; then
  useradd -rs /bin/false mysqld_exp
fi

LOCAL_TAR=$(ls "$SCRIPT_DIR"/mysqld_exporter-*.linux-"$ARCH".tar.gz 2>/dev/null | head -n 1 || true)
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

if [[ -n "$LOCAL_TAR" ]]; then
  echo "Используется локальный архив: $LOCAL_TAR"
  tar -xzf "$LOCAL_TAR" -C "$TMP_DIR"
else
  LATEST_TAG=$(curl -s https://api.github.com/repos/prometheus/mysqld_exporter/releases/latest | grep -oE '"tag_name":\s*"v[^"]+"' | head -n 1 | cut -d'"' -f4)
  if [[ -z "$LATEST_TAG" ]]; then
    echo "Не удалось получить версию с GitHub. Скачайте mysqld_exporter-*.linux-${ARCH}.tar.gz вручную рядом со скриптом."
    exit 1
  fi
  VER="${LATEST_TAG#v}"
  URL="https://github.com/prometheus/mysqld_exporter/releases/download/${LATEST_TAG}/mysqld_exporter-${VER}.linux-${ARCH}.tar.gz"
  echo "Скачивание $URL ..."
  curl -fsSL "$URL" -o "$TMP_DIR/mysqld_exporter.tar.gz"
  tar -xzf "$TMP_DIR/mysqld_exporter.tar.gz" -C "$TMP_DIR"
fi

BIN_PATH=$(find "$TMP_DIR" -type f -name "mysqld_exporter" | head -n 1)
cp "$BIN_PATH" /usr/local/bin/mysqld_exporter
chmod 755 /usr/local/bin/mysqld_exporter
if command -v restorecon &>/dev/null; then
  restorecon -v /usr/local/bin/mysqld_exporter || true
fi

echo "=== Конфигурация учетных данных mysqld_exporter ==="
mkdir -p /etc/mysqld_exporter
cat > /etc/mysqld_exporter/.my.cnf << EOF
[client]
user=exporter
password=${EXP_PASS}
host=localhost
port=3306
EOF
chown -R mysqld_exp:mysqld_exp /etc/mysqld_exporter
chmod 600 /etc/mysqld_exporter/.my.cnf
if command -v restorecon &>/dev/null; then
  restorecon -Rv /etc/mysqld_exporter || true
fi

echo "=== Настройка systemd-службы mysqld_exporter ==="
cat > /etc/systemd/system/mysqld_exporter.service << 'EOF'
[Unit]
Description=Prometheus MariaDB/MySQL Exporter
Wants=network-online.target mariadb.service
After=network-online.target mariadb.service
Requires=mariadb.service

[Service]
User=mysqld_exp
Group=mysqld_exp
Type=simple
ExecStart=/usr/local/bin/mysqld_exporter --config.my-cnf=/etc/mysqld_exporter/.my.cnf --web.listen-address=:9104
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now mysqld_exporter

echo "=== Подключение цели mysql_db в Prometheus ==="
PROM_CFG="/etc/prometheus/prometheus.yml"
if ! grep -q "job_name: 'mysql_db'" "$PROM_CFG" && ! grep -q 'job_name: "mysql_db"' "$PROM_CFG"; then
  cat >> "$PROM_CFG" << 'EOF'

  - job_name: 'mysql_db'
    static_configs:
      - targets: ['127.0.0.1:9104']
EOF
fi

systemctl restart prometheus
sleep 2

echo ""
echo "=== Проверка служб и метрик ==="
systemctl --no-pager -l status mariadb | head -n 12
echo "---"
systemctl --no-pager -l status mysqld_exporter | head -n 12
echo "---"
echo "Первые метрики mysql_ с :9104/metrics:"
curl -s http://127.0.0.1:9104/metrics | grep '^mysql_' | head -n 10

echo ""
echo "=================================================================="
echo "КОНТРОЛЬНАЯ ТОЧКА (Часть 8). Сделайте скриншоты с Proxmox и ВМ:"
echo "1. Служба mariadb в статусе active (running)"
echo "2. Вывод SHOW GRANTS FOR 'exporter'@'localhost';"
echo "3. Служба mysqld_exporter в статусе active (running) и http://127.0.0.1:9104/metrics"
echo "4. Цель mysql_db в состоянии UP на http://127.0.0.1:9090/targets"
echo "=================================================================="
