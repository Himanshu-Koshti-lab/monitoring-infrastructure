# Monitoring Infrastructure

A local monitoring stack with **Prometheus**, **Grafana** and **Node Exporter**, run with Docker Compose.

## Layout

```
monitoring-infrastructure/
├── docker-compose.yml              # Prometheus, Grafana, Node Exporter
├── prometheus/
│   └── prometheus.yml              # Scrape configuration
├── grafana/
│   ├── provisioning/
│   │   ├── datasources/            # Auto-adds Prometheus as a datasource
│   │   └── dashboards/             # Tells Grafana where to load dashboards from
│   └── dashboards/                 # Dashboard JSON files (auto-loaded)
├── docs/                           # Guides for connecting Java and Node apps, screenshots
└── README.md
```

## Screenshots

**Grafana: Node Overview dashboard**

![Grafana Node Overview dashboard](docs/images/grafana-node-overview.png)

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

The **Node Overview** dashboard (CPU, memory, disk, network) appears under the *Infrastructure* folder in Grafana.

### Grafana credentials

Set them through environment variables or a `.env` file next to `docker-compose.yml`:

```env
GRAFANA_ADMIN_USER=admin
GRAFANA_ADMIN_PASSWORD=change-me
```

## Monitoring your own applications

See [`docs/`](docs/README.md) for how to expose metrics from an application and connect it to Prometheus:

- [Overview: producer and consumer mapping](docs/README.md)
- [Java (Spring Boot and plain Java)](docs/java-application.md)
- [Node.js (Express and plain Node)](docs/node-application.md)

## Common tasks

**Add a scrape target** — add a job to `prometheus/prometheus.yml`, then reload without restarting:

```bash
curl -X POST http://localhost:9090/-/reload
```

**Add a dashboard** — drop an exported dashboard JSON into `grafana/dashboards/`. Grafana picks it up within 30 seconds.

**Stop the stack**

```bash
docker compose down        # keep data
docker compose down -v     # also delete Prometheus and Grafana data
```
