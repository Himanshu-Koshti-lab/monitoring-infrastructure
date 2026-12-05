# Operations

Everyday tasks: adding scrape targets and dashboards, stopping the stack, and deleting data.

## Add a scrape target

Add a job to `prometheus/prometheus.yml` ([how](connecting-apps.md#step-2-map-the-producer-to-prometheus)), then
reload Prometheus without restarting it:

```bash
curl -X POST http://localhost:9090/-/reload
```

Check it under **Status → Targets** at http://localhost:9090.

## Add a dashboard

Export a dashboard as JSON and put it in `grafana/dashboards/`. Grafana picks it up within 30 seconds.

## Stop and clean up

```bash
./monitoring.sh stop       # stop the containers, keep the data
docker compose down        # remove the containers, keep the data
docker compose down -v     # also delete all metrics, logs and Grafana data
```

## Check the stack

```bash
./monitoring.sh status     # exit code 1 if any service is unhealthy
./monitoring.sh version
```

If an app's metrics or logs don't arrive, see [connecting apps](connecting-apps.md#when-the-app-cant-be-reached) and
[logs troubleshooting](logs.md#troubleshooting).

*See also:* [configuration.md](configuration.md)
