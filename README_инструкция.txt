Порядок выполнения Практической работы №6-9 (Вариант Б: MariaDB) на ВМ РЕД ОС 8:

ВАЖНО: На всех скриншотах контрольных точек должны быть видны И интерфейс Proxmox, И окно ВМ!

======================================================================
1. ЧТО ОТКРЫТЬ ДЛЯ СКРИНШОТОВ УЖЕ СДЕЛАННЫХ ЧАСТЕЙ 1-7
======================================================================
Части 1-3:
  1) Терминал ВМ (выполнить и заскринить, число строк и 3-5 метрик записать в отчет):
     systemctl status prometheus node_exporter
     curl -s http://127.0.0.1:9100/metrics | wc -l
     curl -s http://127.0.0.1:9100/metrics | grep -E '^(node_cpu_seconds_total|node_memory_MemAvailable_bytes|node_load1)' | head -n 5
  2) Браузер ВМ: http://127.0.0.1:9090/graph
  3) Браузер ВМ: http://127.0.0.1:9100/metrics
  4) Браузер ВМ: http://127.0.0.1:9090/targets (цель node_1 в состоянии UP)

Части 4-7:
  5) Браузер ВМ: http://127.0.0.1:3000 -> Home -> Connections -> Data Sources -> Prometheus -> Save & Test (скриншот зеленого сообщения)
  6) Браузер ВМ: дашборд 1860 (Node Exporter Full) с отображающимися графиками
  7) Браузер ВМ: ваш дашборд "Учебный стенд" с 3 панелями (Time series):
     - Занятость ЦП (%):
       100 - (avg(rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)
     - Свободная доля доступной памяти (%):
       (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes) * 100
     - Скорость чтения с диска (байт/с):
       sum(rate(node_disk_read_bytes_total[5m]))

======================================================================
2. ПРОДОЛЖЕНИЕ: ЧАСТЬ 8 (MariaDB и mysqld_exporter, пароль везде: 123)
======================================================================
Запустите на ВМ:
  sudo bash 03_mariadb_and_exporter.sh
  (В mysql_secure_installation задайте пароль root: 123)

Скриншоты Части 8:
  8) Терминал ВМ: вывод скрипта (mariadb active(running), SHOW GRANTS FOR 'exporter'@'localhost', mysqld_exporter active(running))
     (Если нужно вывести повторно: bash check_part8.sh)
  9) Браузер ВМ: http://127.0.0.1:9104/metrics (метрики mysql_...)
 10) Браузер ВМ: http://127.0.0.1:9090/targets (цель mysql_db в состоянии UP)

======================================================================
3. ЧАСТЬ 9 (Дашборд СУБД и нагрузка)
======================================================================
  1) В Grafana импортируйте дашборд MariaDB (id=7362 или актуальный с grafana.com/grafana/dashboards).
  2) Создайте свою панель (Time series) с метриками СУБД:
     - Число подключений: mysql_global_status_threads_connected
     - Запросы в секунду: rate(mysql_global_status_queries[5m])
  3) Сделайте скриншот дашборда "до нагрузки".
  4) Запустите:
     bash 04_load_test_mariadb.sh
  5) Во время нагрузки сделайте скриншот дашборда MariaDB и дашборда 1860 рядом.

======================================================================
4. ЧАСТЬ 10 (SSL для Grafana — redsite.ru)
======================================================================
  1) Запустите:
     sudo bash 05_ssl_grafana.sh
  2) Перезапустите браузер в ВМ и снимите скриншоты:
     - https://redsite.ru:3000 (замок без предупреждений)
     - http://127.0.0.1:3000 (отказ соединения)
     - https://127.0.0.1:3000 (предупреждение о несоответствии имени)
     - http://127.0.0.1:9090/targets (все цели UP)
  3) Добавьте в дашборд "Учебный стенд" панель "Активные TCP-соединения":
     node_netstat_Tcp_CurrEstab
   4) Запустите нагрузку на HTTPS:
     while true; do curl -s -o /dev/null https://redsite.ru:3000; done
     Сравните curl с флагом -k и без, снимите скриншот дашборда 1860 и панели node_netstat_Tcp_CurrEstab, остановите цикл (Ctrl+C).

======================================================================
5. СБРОС ПАРОЛЯ GRAFANA (если забыли пароль от admin)
======================================================================
sudo grafana-cli --homepath /usr/share/grafana --config /etc/grafana/grafana.ini --configOverrides="cfg:default.paths.data=/var/lib/grafana" admin reset-admin-password LabPass1
sudo systemctl restart grafana-server

Если после этого не пускает — проверить, где лежит база grafana.db:
sudo find / -name "grafana.db" 2>/dev/null
