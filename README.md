# Monitoring Infrastructure

A local monitoring stack with **Prometheus**, **Grafana**, **Node Exporter**, **Loki** and **Grafana Alloy**, run with Docker Compose: metrics and logs in one place.

## Layout

```
monitoring-infrastructure/
├── docker-compose.yml              # All services
├── prometheus/
│   └── prometheus.yml              # Scrape configuration
├── loki/
│   └── loki-config.yml             # Log storage and retention
├── alloy/
│   └── config.alloy                # Log collection: labeled containers and app-logs/
├── app-logs/                       # Drop host app log files here: app-logs/<app>/*.log
├── grafana/
│   ├── provisioning/
│   │   ├── datasources/            # Auto-adds Prometheus and Loki as datasources
│   │   └── dashboards/             # Tells Grafana where to load dashboards from
│   └── dashboards/                 # Dashboard JSON files (auto-loaded)
├── docs/                           # Guides for connecting Java and Node apps, screenshots
└── README.md
```

## Screenshots

**Grafana: Node Overview dashboard**

![Grafana Node Overview dashboard](docs/images/grafana-node-overview.png)

**Grafana: Container Logs dashboard (Loki)**

![Grafana Container Logs dashboard](docs/images/grafana-container-logs.png)

**Prometheus: all scrape targets up**

![Prometheus target health](docs/images/prometheus-targets.png)

<details>
<summary>More screenshots</summary>

**Grafana: provisioned Prometheus data source**

![Grafana Prometheus data source](docs/images/grafana-datasource.png)

**Prometheus: CPU usage query**

![Prometheus CPU query](docs/images/prometheus-query.png)

</details>

## Getting started

```bash
docker compose up -d
```

| Service       | URL                    | Notes                        |
|---------------|------------------------|------------------------------|
| Grafana       | http://localhost:3000  | Login `admin` / `admin`      |
| Prometheus    | http://localhost:9090  | Check **Status → Targets**   |
| Node Exporter | http://localhost:9100  | Raw host metrics             |
| Loki          | http://localhost:3100  | Log storage, `/ready` for status |
| Alloy         | http://localhost:12345 | Log collector UI             |

Two dashboards appear under the *Infrastructure* folder in Grafana:

- **Node Overview**: CPU, memory, disk and network
- **Container Logs**: logs from your application containers and from `app-logs/`, with search

To collect a container's logs, give it the label `monitoring.logs=true`. Other containers are ignored. See [Logs with Loki](docs/logs.md).

### Grafana credentials

Set them through environment variables or a `.env` file next to `docker-compose.yml`:

```env
GRAFANA_ADMIN_USER=admin
GRAFANA_ADMIN_PASSWORD=change-me
```

## Monitoring your own applications

See [`docs/`](docs/README.md) for how to connect an application's metrics and logs:

- **[Onboarding a new Java or Node.js app (metrics and logs)](docs/onboarding.md)** ← start here
- [Overview: producer and consumer mapping](docs/README.md)
- [Java (Spring Boot and plain Java)](docs/java-application.md)
- [Node.js (Express and plain Node)](docs/node-application.md)
- [Logs with Loki](docs/logs.md)

## Common tasks

**Add a scrape target** — add a job to `prometheus/prometheus.yml`, then reload without restarting:

```bash
curl -X POST http://localhost:9090/-/reload
```

**Add a dashboard** — drop an exported dashboard JSON into `grafana/dashboards/`. Grafana picks it up within 30 seconds.

**Stop the stack**

```bash
docker compose down        # keep data
docker compose down -v     # also delete all metrics, logs and Grafana data
```
