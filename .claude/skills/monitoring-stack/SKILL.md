---
name: monitoring-stack
description: Run, check and extend this repo's local monitoring stack (Prometheus, Grafana, Node Exporter, Loki, Grafana Alloy on Docker Compose). Use when asked to start, stop or check the stack, onboard a Java or Node.js app's metrics or logs, add a Prometheus scrape job, add a Grafana dashboard, query logs with LogQL, or debug a target that is DOWN or logs that don't show up in Loki.
---

# Monitoring stack

A Docker Compose stack: **Prometheus** (metrics), **Grafana** (dashboards), **Node Exporter** (host metrics), **Loki** (log storage) and **Grafana Alloy** (log collection). Everything is configured by files in this repo; there is no manual UI setup.

## Services

| Service | URL | Health check | Config |
|---------|-----|--------------|--------|
| Grafana | http://localhost:3000 (`admin`/`admin` unless `.env` sets `GRAFANA_ADMIN_USER` / `GRAFANA_ADMIN_PASSWORD`) | `/api/health` | `grafana/provisioning/`, `grafana/dashboards/` |
| Prometheus | http://localhost:9090 | `/-/healthy` | `prometheus/prometheus.yml` |
| Loki | http://localhost:3100 | `/ready` | `loki/loki-config.yml` |
| Alloy | http://localhost:12345 | `/-/ready` | `alloy/config.alloy` |
| Node Exporter | http://localhost:9100/metrics | `/metrics` | `docker-compose.yml` |

Ports 3000, 3100, 9090, 9100 and 12345 are taken. Don't give an app one of them.
Metrics and logs are kept 15 days. The Docker network is `monitoring-infrastructure_monitoring`.

## Running the stack

Always use the script; it works from any folder:

```bash
./monitoring.sh start     # up -d, then waits (STARTUP_TIMEOUT, default 120s) until all services are healthy
./monitoring.sh status    # container state + health of each service; exit 1 if any is unhealthy
./monitoring.sh stop      # stop, data kept
./monitoring.sh restart
./monitoring.sh version
```

- `docker compose down -v` deletes **all** metrics, logs and Grafana data. Never run it without the user asking for exactly that.
- To debug one service: `docker compose logs <service>` (`prometheus`, `grafana`, `loki`, `alloy`, `node-exporter`).

## Common changes

**Add a scrape target.** Add a job to `prometheus/prometheus.yml`, then reload (lifecycle API is enabled, no restart needed):

```yaml
  - job_name: orders-service
    metrics_path: /actuator/prometheus        # Java (Spring Boot). Omit for Node (/metrics)
    static_configs:
      - targets: ["orders-service:8080"]      # App in Docker on the monitoring network
      # - targets: ["host.docker.internal:8080"]  # App running on the host
```

```bash
curl -X POST http://localhost:9090/-/reload
```

Then check http://localhost:9090/targets shows the job as UP.

**Add a dashboard.** Put the exported JSON in `grafana/dashboards/`. Grafana loads it within 30 seconds into the *Infrastructure* folder. Existing: `node-overview.json`, `container-logs.json`.

**Change log retention.** `retention_period` in `loki/loki-config.yml`; metrics retention is `--storage.tsdb.retention.time` in `docker-compose.yml`. Restart that service after.

## Onboarding an app

Full step-by-step guide: `docs/onboarding.md` (Java/Spring Boot and Node/Express, with code). Detail: `docs/java-application.md`, `docs/node-application.md`, `docs/logs.md`.

Use **one name** for the app everywhere (Prometheus job, container name or log folder, `application`/`app` tag), lowercase with dashes.

| | Metrics | Logs |
|---|---|---|
| **App in Docker** | Join external network `monitoring-infrastructure_monitoring`; scrape `<container>:<port>` | Add label `monitoring.logs: "true"` (recreate the container); log to stdout |
| **App on the host** | Listen on `0.0.0.0`; scrape `host.docker.internal:<port>`; allow the monitoring subnet through the firewall | Write `*.log` files to `app-logs/<app>/` (or `APP_LOG_DIR` in `.env`) |

Alloy only collects containers that opt in with `monitoring.logs=true`. Log files must be in a subfolder: `app-logs/<app>/x.log`, not `app-logs/x.log`. Prefer JSON log lines.

## Querying

PromQL (Prometheus or Grafana Explore):

```promql
up{job="orders-service"}
sum(rate(http_server_requests_seconds_count{job="orders-service"}[5m]))   # Java req/s
sum(rate(http_requests_total{job="orders-service"}[5m]))                  # Node req/s
```

LogQL (Grafana Explore → Loki):

```logql
{container="orders-service"}                         # App in Docker
{app="orders-service"}                               # App on the host (log file)
{app="orders-service"} | json | level="error"
sum by (container) (rate({source="docker"}[5m]))
```

Loki labels: `container`, `service`, `compose_project`, `stream`, `source` (`docker` or `file`), `app` (file logs). Never turn IDs (order, user, request) into labels; filter them with `| json`.

## Troubleshooting

| Symptom | Check |
|---------|-------|
| Target DOWN with `context deadline exceeded`, app on host | App listens on `127.0.0.1`, or the host firewall blocks Docker. Get the subnet with `docker network inspect monitoring-infrastructure_monitoring -f '{{range .IPAM.Config}}{{.Subnet}}{{end}}'` and allow it to the app port (e.g. `sudo ufw allow from <subnet> to any port 8080 proto tcp`). Ask before changing firewall rules. |
| Target DOWN, app in Docker | Container not on `monitoring-infrastructure_monitoring`, or wrong port / `metrics_path`. |
| No container logs | `docker inspect -f '{{index .Config.Labels "monitoring.logs"}}' <container>` must print `true`; then see `loki.source.docker.containers` in the Alloy UI. |
| No file logs | File must end in `.log` inside `app-logs/<app>/`; `docker exec alloy ls /var/log/apps/<app>`. |
| Loki not ready | `curl localhost:3100/ready`, then `docker logs loki`. |

## In Kubernetes (kind)

One stack in `infra-dev` watches the dev namespaces: `make deploy`, `make port-forward` (Grafana :8105, Prometheus
:8106), `make status` (targets), `make grafana-password`. An app opts in with the pod annotations
`prometheus.io/scrape: "true"`, `prometheus.io/port`, `prometheus.io/path`; logs and container CPU/memory need
nothing. The NetworkPolicy `allow-monitoring` in each namespace lets Prometheus in. Labels: `namespace`, `pod`,
`app`, `env`, `group`. Details: `docs/kubernetes.md`.

## Releasing a change

The version is in `VERSION` (SemVer); every release gets an entry in `CHANGELOG.md` with the compare link at the bottom. Update both when a change adds or changes behaviour, and update `README.md` if the layout, commands or services change.
