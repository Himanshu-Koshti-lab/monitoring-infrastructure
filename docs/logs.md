# Logs with Loki

The stack collects logs with **Grafana Alloy** and stores them in **Loki**. You view and search them in Grafana, next to your metrics.

```
┌────────────────────────┐
│ Docker containers      │──┐
│ (stdout / stderr)      │  │      ┌───────┐      ┌──────┐      ┌─────────┐
└────────────────────────┘  ├────► │ Alloy │ ───► │ Loki │ ◄─── │ Grafana │
┌────────────────────────┐  │      └───────┘      └──────┘      └─────────┘
│ Log files on the host  │──┘
│ app-logs/<app>/*.log   │
└────────────────────────┘
```

| Service | URL | Purpose |
|---------|-----|---------|
| Loki | http://localhost:3100 | Stores logs. `/ready` shows its status. |
| Alloy | http://localhost:12345 | Collects logs. The UI shows each pipeline and its health. |

Logs are kept for **15 days**, the same as metrics. To change this, edit `retention_period` in [`loki/loki-config.yml`](../loki/loki-config.yml).

## Viewing logs

- **Dashboard:** open **Dashboards → Infrastructure → Container Logs**. Pick containers and type a search term at the top.
- **Explore:** open **Explore**, choose the **Loki** data source, and write queries yourself.

## Getting your application's logs in

### Option 1: The app runs in Docker (add one label)

Alloy collects only containers that **opt in** with the label `monitoring.logs=true`. Every other container on the host, such as databases or this monitoring stack itself, is ignored.

Your app only has to log to **stdout/stderr**, which is the default for most frameworks in containers. Then add the label.

**Docker Compose:**

```yaml
services:
  orders-service:
    image: orders-service:latest
    labels:
      monitoring.logs: "true"
```

**docker run:**

```bash
docker run -d --label monitoring.logs=true --name orders-service orders-service:latest
```

Labels are set when a container is created, so an existing container must be recreated (`docker compose up -d`) to pick up the label. Alloy notices new containers within a few seconds, with no restart needed.

To collect another container, such as a database, add the same label to it.

Labels you can filter on in Loki:

| Label | Example | Comes from |
|-------|---------|------------|
| `container` | `orders-service` | Container name |
| `service` | `orders-service` | Docker Compose service name |
| `compose_project` | `shop` | Docker Compose project |
| `stream` | `stdout` / `stderr` | Output stream |

```logql
{container="orders-service"}
```

### Option 2: The app runs directly on the host (log files)

Write the app's logs to a file in its own folder under `app-logs/`:

```
monitoring-infrastructure/
└── app-logs/
    ├── orders-service/
    │   └── app.log
    └── payment-worker/
        └── app.log
```

Alloy picks up every `*.log` file within 10 seconds. The folder name becomes the `app` label:

```logql
{app="orders-service"}
```

To use a different folder, such as `/var/log/myapps`, set it in `.env` and recreate Alloy:

```env
APP_LOG_DIR=/var/log/myapps
```

```bash
docker compose up -d alloy
```

Alloy remembers how far it has read in each file, so a restart doesn't send lines twice.

**Java (Spring Boot)**, in `application.yml`:

```yaml
logging:
  file:
    name: /home/you/monitoring-infrastructure/app-logs/orders-service/app.log
  structured:
    format:
      file: ecs        # JSON lines (Spring Boot 3.4+). Use "logstash" for Logstash-style JSON.
```

For plain Logback, use a `FileAppender` with `net.logstash.logback.encoder.LogstashEncoder` to write JSON.

**Node.js (pino)**:

```js
const pino = require('pino');

const logger = pino(pino.destination({
  dest: '/home/you/monitoring-infrastructure/app-logs/orders-service/app.log',
  mkdir: true,
}));

logger.info({ orderId: 123 }, 'order created');
```

pino writes JSON by default. With winston, use a `File` transport with `format.json()`.

### Option 3: Push straight to Loki

Apps can also send logs over HTTP to `http://<this-host>:3100` without files or Alloy. This suits apps on other machines:

- **Java:** the [loki4j](https://github.com/loki4j/loki-logback-appender) Logback appender
- **Node.js:** [pino-loki](https://github.com/Julien-R44/pino-loki) or [winston-loki](https://github.com/JaniAnttonen/winston-loki)
- **OpenTelemetry:** send OTLP logs to `http://<this-host>:3100/otlp`

Check each library's README for its current settings. Keep labels to a small set, such as app, env and level.

## Write logs as JSON

JSON logs let you filter on any field without setting anything up:

```json
{"time":"2026-11-29T12:00:00Z","level":"error","msg":"payment failed","orderId":"123","traceId":"abc"}
```

```logql
{app="orders-service"} | json | level="error" and orderId="123"
```

Plain text works too, but you can only search it as text.

**Don't put changing values in labels.** Values like order IDs, user IDs or request IDs belong in the log line, not in labels. Every distinct label value creates a new stream, and that slows Loki down. Filter them with `| json` instead.

## LogQL cheat sheet

| What | Query |
|------|-------|
| All logs from an app | `{app="orders-service"}` |
| Lines containing text | `{app="orders-service"} \|= "timeout"` |
| Lines not containing text | `{app="orders-service"} != "healthcheck"` |
| Regex, case-insensitive | `{app="orders-service"} \|~ "(?i)error\|exception"` |
| Parse JSON and filter on a field | `{app="orders-service"} \| json \| level="error"` |
| Errors per minute (graphable) | `sum(count_over_time({app="orders-service"} \| json \| level="error" [1m]))` |
| Log volume by container | `sum by (container) (rate({source="docker"}[5m]))` |

## Linking logs and metrics

Use the same names in both. For example, Prometheus job `orders-service` and log label `app="orders-service"`. Then in Grafana you can open **Explore → Split** to put a metrics graph and the logs side by side for the same time range.

## Troubleshooting

| Problem | Check |
|---------|-------|
| No logs for a container | Check the label: `docker inspect -f '{{index .Config.Labels "monitoring.logs"}}' <container>` must print `true`. Then check `loki.source.docker.containers` in the Alloy UI at http://localhost:12345. |
| No logs from a file | The file must end in `.log` and be in a subfolder: `app-logs/<app>/x.log`, not `app-logs/x.log`. |
| File is there but still nothing | Run `docker exec alloy ls /var/log/apps/<app>` to check that Alloy can see the file. |
| Loki not ready | `curl localhost:3100/ready`, then `docker logs loki`. |
