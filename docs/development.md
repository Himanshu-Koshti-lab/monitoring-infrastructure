# Development

How the repository is laid out, and how to cut a release.

## Repository layout

```
monitoring-infrastructure/
├── docker-compose.yml              all services
├── monitoring.sh                   start, stop, restart and check the stack
├── VERSION                         the current version
├── CHANGELOG.md                    changes in each release
├── prometheus/prometheus.yml       scrape configuration
├── loki/loki-config.yml            log storage and retention
├── alloy/config.alloy              log collection: labelled containers and app-logs/
├── app-logs/                       host app log files: app-logs/<app>/*.log
├── grafana/
│   ├── provisioning/datasources/   adds Prometheus and Loki as data sources
│   ├── provisioning/dashboards/    tells Grafana where to load dashboards from
│   └── dashboards/                 dashboard JSON files, loaded automatically
└── docs/                           these pages and their screenshots (images/)
```

What each file configures is in [configuration.md](configuration.md#files).

## Releasing

The project uses [Semantic Versioning](https://semver.org/).

1. **Change PR.** Add the change to `CHANGELOG.md`, and update the matching page in `docs/`. If a screen changed,
   retake the screenshots in `docs/images/`.
2. **Release PR.** Set the new version in `VERSION`, and date its section in `CHANGELOG.md`.
3. After the merge: `git tag -a vX.Y.Z -m "vX.Y.Z: <summary>"`, push the tag, then `gh release create vX.Y.Z`.
