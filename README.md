# Monitoring Infrastructure

A local monitoring stack with **Prometheus**, **Grafana**, **Node Exporter**, **Loki** and **Grafana Alloy**, run with Docker Compose: metrics and logs in one place.

## Layout

```
monitoring-infrastructure/
├── docker-compose.yml              # All services
├── monitoring.sh                   # Start, stop, restart and check the stack
├── VERSION                         # Current version
├── CHANGELOG.md                    # Changes in each release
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
./monitoring.sh start
```

The script starts every service, waits until all of them are healthy, then prints their URLs:

```
==> All services are up.
  ✔ Grafana        http://localhost:3000
  ✔ Prometheus     http://localhost:9090
  ✔ Loki           http://localhost:3100
  ✔ Alloy          http://localhost:12345
  ✔ Node Exporter  http://localhost:9100/metrics
```

| Command | What it does |
|---------|--------------|
| `./monitoring.sh start` | Start all services and wait until they are healthy (up to 120s) |
| `./monitoring.sh stop` | Stop all services. Data is kept. |
| `./monitoring.sh restart` | Stop, then start |
| `./monitoring.sh status` | Show container state and a health check of each service |
| `./monitoring.sh version` | Show the stack's version |

The script works from any folder, for example `~/Work/monitoring-infrastructure/monitoring.sh status`. `start` and `status` exit with code `1` if a service is unhealthy, so they can be used in other scripts. To wait longer on slow machines, run `STARTUP_TIMEOUT=300 ./monitoring.sh start`.

Plain `docker compose up -d` and `docker compose stop` work too.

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

To run a Spring Boot or Node.js project on this stack together with [PGaas](https://github.com/Himanshu-Koshti-lab/PGaas) (database console) and [RPaaS](https://github.com/Himanshu-Koshti-lab/RPaaS) (releases and RFCs), see **[platform-docs](https://github.com/Himanshu-Koshti-lab/platform-docs)**, including its [port map](https://github.com/Himanshu-Koshti-lab/platform-docs/blob/main/docs/architecture.md#port-map-local).

## Common tasks

**Add a scrape target** — add a job to `prometheus/prometheus.yml`, then reload without restarting:

```bash
curl -X POST http://localhost:9090/-/reload
```

**Add a dashboard** — drop an exported dashboard JSON into `grafana/dashboards/`. Grafana picks it up within 30 seconds.

**Stop the stack**

```bash
./monitoring.sh stop       # stop containers, keep data
docker compose down        # remove containers, keep data
docker compose down -v     # also delete all metrics, logs and Grafana data
```
