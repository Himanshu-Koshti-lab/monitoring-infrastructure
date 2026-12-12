# Changelog

All notable changes to this project are listed here.
This project uses [Semantic Versioning](https://semver.org/): `MAJOR.MINOR.PATCH`.

## [Unreleased]

### Removed
- **qa and prod.** kind runs only dev, so the docs, README and comments describe the stack watching `infra-dev` and
  `product-dev`; the prod screenshot is gone. The `env` label rules still accept `qa`, `stage` and `prod` names, for
  when an environment is added back.

### Changed
- **kind runs one Node Exporter pod instead of one per node.** kind's nodes share the machine's kernel, so every pod
  reported the same numbers. The dev overlay pins the DaemonSet to the control-plane node: ~10 MiB and 1 pod instead
  of ~30 MiB and 3. `deploy/base` still runs one per node, for real clusters.

## [1.3.0] - 2026-12-06

### Added
- **Runs in Kubernetes (kind).** `make deploy` puts one stack in `infra-dev` that watches every environment: dev,
  qa and prod. Manifests in `deploy/` (Kustomize), guide in `docs/kubernetes.md`.
  - Logs of every pod through the Kubernetes API (one Alloy, no DaemonSet); CPU and memory of every container from
    the kubelets (cAdvisor); node metrics from a Node Exporter DaemonSet.
  - Apps opt in to metrics scraping with the pod annotations `prometheus.io/scrape`, `port` and `path`; no scrape
    job to add.
  - Every series and log line is labelled `namespace`, `pod`, `app`, `env` and `group`.
  - New dashboard **Kubernetes apps**: memory and CPU by namespace and pod, HTTP rate, p95 latency and 5xx, JVM and
    Node.js heap, database pool, and logs, filtered by environment, namespace and app.
  - Grafana's admin password is generated into the Secret `grafana-admin` (`make grafana-password`).
  - Images pinned: Prometheus v3.16.0, Grafana 13.3.2, Loki 3.7.11, Alloy v1.22.0, Node Exporter v1.13.1.

### Changed
- Docs reorganised. The README is now short: what the stack is, three screenshots, and how to run it. The rest moved
  to `docs/`, one topic per page: `getting-started.md`, `configuration.md` (every setting, now including
  `APP_LOG_DIR` and `STARTUP_TIMEOUT`), `operations.md` and `development.md`. The connecting-apps overview moved from
  `docs/README.md` to `docs/connecting-apps.md`, and `docs/README.md` is now the index, grouped by audience.

## [1.2.0] - 2026-11-29

### Added
- `monitoring.sh` script with `start`, `stop`, `restart`, `status` and `version` commands.
  - `start` waits until every service passes its health check, then prints the URLs.
  - `start` and `status` exit with code `1` if any service is unhealthy.
- `VERSION` file and this changelog.

### Changed
- README *Getting started* and *Stop the stack* sections now use `monitoring.sh`.

## [1.1.0] - 2026-11-29

### Added
- Loki for log storage, with 15-day retention.
- Grafana Alloy for log collection: opt-in Docker containers (label `monitoring.logs=true`) and log files in `app-logs/<app>/*.log`.
- Loki data source and **Container Logs** dashboard in Grafana.
- Prometheus scrape jobs for Loki and Alloy.
- `docs/onboarding.md`: onboarding guide for Java and Node.js apps (metrics and logs).
- `docs/logs.md`: logging guide and LogQL cheat sheet.

## [1.0.0] - 2026-11-29

### Added
- Docker Compose stack with Prometheus, Grafana and Node Exporter.
- Grafana provisioning for the Prometheus data source and file-based dashboards.
- **Node Overview** dashboard.
- `docs/` guides for exposing metrics from Java and Node.js apps.
- Screenshots in the README.

[Unreleased]: https://github.com/Himanshu-Koshti-lab/monitoring-infrastructure/compare/v1.3.0...HEAD
[1.3.0]: https://github.com/Himanshu-Koshti-lab/monitoring-infrastructure/compare/v1.2.0...v1.3.0
[1.2.0]: https://github.com/Himanshu-Koshti-lab/monitoring-infrastructure/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/Himanshu-Koshti-lab/monitoring-infrastructure/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/Himanshu-Koshti-lab/monitoring-infrastructure/releases/tag/v1.0.0
