# Lab 6-9 (РЕД ОС 8 — Prometheus, Grafana, MariaDB, SSL)

## Сброс пароля Grafana (логин `admin`, новый пароль `LabPass1`)

```bash
sudo grafana-cli --homepath /usr/share/grafana --config /etc/grafana/grafana.ini --configOverrides="cfg:default.paths.data=/var/lib/grafana" admin reset-admin-password LabPass1
sudo systemctl restart grafana-server
```

Если после этого не пускает, проверить расположение базы `grafana.db`:
```bash
sudo find / -name "grafana.db" 2>/dev/null
```
