# Changelog

All notable changes to this project are listed here.
This project uses [Semantic Versioning](https://semver.org/): `MAJOR.MINOR.PATCH`.

## [Unreleased]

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

[1.2.0]: https://github.com/Himanshu-Koshti-lab/monitoring-infrastructure/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/Himanshu-Koshti-lab/monitoring-infrastructure/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/Himanshu-Koshti-lab/monitoring-infrastructure/releases/tag/v1.0.0
