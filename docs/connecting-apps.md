# Connecting Applications to the Monitoring Stack

This guide explains how to get metrics from your own Java or Node.js application into Prometheus and Grafana.

## How it works

There are two roles:

| Role | Who | What it does |
|------|-----|--------------|
| **Producer** | Your application | Exposes its metrics as text on an HTTP endpoint, usually `/metrics` |
| **Consumer** | Prometheus | Calls that endpoint every 15 seconds and stores the values |

Grafana then reads from Prometheus to draw dashboards.

```
┌──────────────────┐   HTTP GET /metrics    ┌────────────┐   PromQL   ┌─────────┐
│ Your application │ ◄───────────────────── │ Prometheus │ ◄───────── │ Grafana │
│    (producer)    │     every 15s (pull)   │ (consumer) │            │         │
└──────────────────┘                        └────────────┘            └─────────┘
```

Prometheus **pulls** data, so your application never sends anything. It only has to:

1. **Expose metrics.** Add a Prometheus client library and serve an HTTP endpoint.
2. **Be reachable.** Prometheus must be able to open a connection to the application's host and port.

Then you tell Prometheus where the application is (see [Step 2](#step-2-map-the-producer-to-prometheus)).

> **New app?** Follow the step-by-step [onboarding guide](onboarding.md) for Java and Node.js, covering both metrics and logs.

## Step 1: Expose metrics from your application

- [Java (Spring Boot or plain Java)](java-application.md)
- [Node.js (Express or plain Node)](node-application.md)

For application **logs**, see [Logs with Loki](logs.md).

## Step 2: Map the producer to Prometheus

Add a job for each application under `scrape_configs` in [`prometheus/prometheus.yml`](../prometheus/prometheus.yml):

```yaml
  - job_name: orders-service            # Name shown in Prometheus and used as the `job` label
    metrics_path: /metrics              # Spring Boot uses /actuator/prometheus
    static_configs:
      - targets: ["host.docker.internal:8080"]
        labels:
          env: dev
```

What to put in `targets` depends on where the application runs:

| Application runs on… | Target to use | Notes |
|----------------------|---------------|-------|
| This machine, outside Docker | `host.docker.internal:<port>` | Already set up in `docker-compose.yml` with `extra_hosts`. The app must listen on `0.0.0.0`, not only `127.0.0.1`, and the host firewall (for example ufw) must allow the port. See [Onboarding, step B.3](onboarding.md#b-app-runs-on-the-host). |
| This machine, in a Docker container | `<container-name>:<port>` | Attach the container to the `monitoring-infrastructure_monitoring` network. |
| Another machine | `<ip-or-hostname>:<port>` | That machine's firewall must allow connections from this one. |

Several instances of the same app go in one job:

```yaml
      - targets: ["10.0.0.11:8080", "10.0.0.12:8080"]
```

### Apply the change

Prometheus reloads its configuration without a restart:

```bash
curl -X POST http://localhost:9090/-/reload
```

### Check the connection

1. Open http://localhost:9090/targets. Your job should show **UP**.
2. If it shows **DOWN**, the error text says why. The usual causes are:
   - `connection refused`: the app isn't listening on that port, or it listens only on `127.0.0.1`.
   - `context deadline exceeded` for a host app: a firewall such as ufw is blocking Docker from reaching the host. See [Onboarding, step B.3](onboarding.md#b-app-runs-on-the-host).
   - `no such host`: the hostname is wrong, or the container isn't on the `monitoring` network.
   - `404`: `metrics_path` doesn't match the app's endpoint.
3. Run a query in Prometheus, such as `up{job="orders-service"}`. A result of `1` means it's being collected.

## Step 3: Show it in Grafana

1. Open http://localhost:3000, then go to **Dashboards → New → New dashboard → Add visualization**.
2. Choose the **Prometheus** data source.
3. Enter a query, such as:

| What | Query |
|------|-------|
| Requests per second | `sum by (route) (rate(http_requests_total{job="orders-service"}[5m]))` |
| 95th percentile latency | `histogram_quantile(0.95, sum by (le) (rate(http_request_duration_seconds_bucket{job="orders-service"}[5m])))` |
| Error rate | `sum(rate(http_requests_total{job="orders-service", status=~"5.."}[5m]))` |
| Is the app up? | `up{job="orders-service"}` |

To keep a dashboard in this repo, export it as JSON (**Share → Export → Save to file**) and save it in [`grafana/dashboards/`](../grafana/dashboards/). Grafana loads it automatically.

## Naming tips

- Use `snake_case` and include the unit: `orders_created_total`, `payment_duration_seconds`.
- Counters (values that only go up) end in `_total`.
- Keep label values to a small, fixed set, such as route, method or status. Never use user IDs, emails or full URLs as labels: every distinct value creates a new time series and can overload Prometheus.

## When the app can't be reached

If Prometheus can't connect to the app, for example because it sits behind NAT or is a short-lived batch job, use a push-based option instead:

- **Pushgateway:** the app sends metrics to a Pushgateway container, and Prometheus collects them from there. This is best for batch jobs.
- **OTLP receiver:** start Prometheus with `--web.enable-otlp-receiver`, and apps that use OpenTelemetry send to `http://<this-host>:9090/api/v1/otlp/v1/metrics`.

Neither is set up in this stack yet.
