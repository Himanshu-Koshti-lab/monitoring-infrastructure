# Getting started

How to start the stack, what runs where, and what Grafana shows out of the box.

## Start it

Needs Docker with Docker Compose.

```bash
./monitoring.sh start
```

The script starts every service, waits until all of them are healthy, and prints their URLs:

```
==> All services are up.
  ✔ Grafana        http://localhost:3000
  ✔ Prometheus     http://localhost:9090
  ✔ Loki           http://localhost:3100
  ✔ Alloy          http://localhost:12345
  ✔ Node Exporter  http://localhost:9100/metrics
```

| Command | Does |
|---|---|
| `./monitoring.sh start` | Start all services and wait until they're healthy (up to 120 s) |
| `./monitoring.sh stop` | Stop all services. Data is kept |
| `./monitoring.sh restart` | Stop, then start |
| `./monitoring.sh status` | Show each container's state and health |
| `./monitoring.sh version` | Show the stack's version |

- The script works from any folder, for example `~/Work/monitoring-infrastructure/monitoring.sh status`.
- `start` and `status` exit with code `1` if a service is unhealthy, so other scripts can use them.
- Plain `docker compose up -d` and `docker compose stop` work too.

## Services

| Service | URL | Notes |
|---|---|---|
| Grafana | http://localhost:3000 | `admin` / `admin`, unless [set](configuration.md#environment-variables) |
| Prometheus | http://localhost:9090 | **Status → Targets** shows what it scrapes |
| Node Exporter | http://localhost:9100 | Raw host metrics |
| Loki | http://localhost:3100 | Log storage. `/ready` shows its status |
| Alloy | http://localhost:12345 | The log collector's UI |

## Dashboards

Grafana adds the Prometheus and Loki data sources itself, and loads two dashboards into the *Infrastructure* folder:

- **Node Overview:** CPU, memory, disk and network.
- **Container Logs:** logs from your app containers and from `app-logs/`, with search.

Only containers labelled `monitoring.logs=true` have their logs collected ([logs.md](logs.md)).

| Prometheus data source | A Prometheus query |
|---|---|
| ![Grafana Prometheus data source](images/grafana-datasource.png) | ![Prometheus CPU query](images/prometheus-query.png) |

*Next:* [onboarding.md](onboarding.md) to connect your app · [operations.md](operations.md)
