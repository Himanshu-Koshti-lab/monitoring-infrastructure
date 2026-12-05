# Configuration

Every setting of the stack, and which file holds what. This is the **only** list of them; the other pages link here.

## Environment variables

Set them in your shell, or in a `.env` file next to `docker-compose.yml`:

| Variable | Default | What it sets |
|---|---|---|
| `GRAFANA_ADMIN_USER` | `admin` | Grafana's admin login |
| `GRAFANA_ADMIN_PASSWORD` | `admin` | Its password. **Change it** if anyone else can reach port 3000 |
| `APP_LOG_DIR` | `./app-logs` | The host folder Alloy reads log files from (`<app>/*.log`) |
| `STARTUP_TIMEOUT` | `120` | Seconds `monitoring.sh start` waits for the services to become healthy |

```env
GRAFANA_ADMIN_USER=admin
GRAFANA_ADMIN_PASSWORD=change-me
```

## Files

| File | Configures |
|---|---|
| `docker-compose.yml` | Every service, its image, ports and volumes. Prometheus keeps 15 days of metrics (`--storage.tsdb.retention.time`) |
| `prometheus/prometheus.yml` | What Prometheus scrapes: the stack itself, plus one job per app ([connecting apps](connecting-apps.md)) |
| `loki/loki-config.yml` | Log storage, and 15 days of retention (`retention_period: 360h`) |
| `alloy/config.alloy` | Log collection: containers labelled `monitoring.logs=true`, and files under `app-logs/` |
| `grafana/provisioning/datasources/` | The Prometheus and Loki data sources, added on start |
| `grafana/provisioning/dashboards/` | Where Grafana loads dashboards from |
| `grafana/dashboards/*.json` | The dashboards themselves (`node-overview.json`, `container-logs.json`) |

## Ports

| Port | Service |
|---|---|
| 3000 | Grafana |
| 9090 | Prometheus |
| 9100 | Node Exporter |
| 3100 | Loki (apps can also push logs here directly) |
| 12345 | Alloy UI |

Running the stack next to PGaas, RPaaS and the other apps? See the
[port map](https://github.com/Himanshu-Koshti-lab/platform-docs/blob/main/docs/architecture.md#port-map-local) in platform-docs.

*See also:* [operations.md](operations.md)
