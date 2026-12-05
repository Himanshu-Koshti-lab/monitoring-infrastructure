# Monitoring Infrastructure

**Metrics and logs in one place, on your machine.** A Docker Compose stack with **Prometheus**, **Grafana**,
**Node Exporter**, **Loki** and **Grafana Alloy**. Grafana comes with both data sources and two dashboards ready.

- **Metrics:** Prometheus scrapes the host (Node Exporter) and any app you map to it.
- **Logs:** Alloy collects logs from labelled containers and from files in `app-logs/`, and sends them to Loki.
- **Dashboards:** *Node Overview* (CPU, memory, disk, network) and *Container Logs* (searchable), kept for 15 days.

![Grafana Node Overview dashboard](docs/images/grafana-node-overview.png)

| Container logs (Loki) | Prometheus targets |
|---|---|
| ![Grafana Container Logs dashboard](docs/images/grafana-container-logs.png) | ![Prometheus target health](docs/images/prometheus-targets.png) |

## Run it

Needs Docker with Docker Compose.

```bash
./monitoring.sh start      # starts everything, waits until healthy, prints the URLs
./monitoring.sh status     # health of each service
./monitoring.sh stop       # stop; data is kept
```

Open **Grafana at http://localhost:3000** (`admin` / `admin` unless you
[set your own](docs/configuration.md#environment-variables)). The dashboards are in the *Infrastructure* folder.

To monitor your own app, start with **[Onboarding a new application](docs/onboarding.md)**.

## Documentation

| | |
|---|---|
| [Getting started](docs/getting-started.md) | Start the stack, service URLs, dashboards |
| [Onboarding](docs/onboarding.md) | Connect a Java or Node.js app's metrics and logs, step by step |
| [Connecting apps](docs/connecting-apps.md) | How Prometheus finds an app: producers, consumers, the mapping |
| [Java](docs/java-application.md) / [Node.js](docs/node-application.md) | Expose metrics from each kind of app |
| [Logs with Loki](docs/logs.md) | Getting logs in, LogQL, troubleshooting |
| [Configuration](docs/configuration.md) | Every setting, and which file holds what |
| [Operations](docs/operations.md) | Add targets and dashboards, stop, delete data |
| [Development](docs/development.md) | Repository layout, releasing |

All pages: **[docs/](docs/README.md)** · Changes: [CHANGELOG.md](CHANGELOG.md) ·
Running it with PGaas and RPaaS: [platform-docs](https://github.com/Himanshu-Koshti-lab/platform-docs) ([how apps use the platforms, with charts](https://github.com/Himanshu-Koshti-lab/platform-docs/blob/main/docs/app-integration-flow.md))
