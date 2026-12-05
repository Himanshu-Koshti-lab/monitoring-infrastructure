# Onboarding a New Application

A step-by-step checklist for adding a new **Java** or **Node.js** application to monitoring, covering both **metrics (Prometheus)** and **logs (Loki)**.

For background and more options, see the detailed guides: [Java metrics](java-application.md), [Node.js metrics](node-application.md), [Logs with Loki](logs.md).

## Overview

| | Metrics → Prometheus | Logs → Loki |
|---|---|---|
| **How it gets there** | Prometheus calls your app's metrics endpoint every 15s | Alloy reads your app's output and sends it to Loki |
| **App runs in Docker** | Join the `monitoring` network and add a scrape job | Add the label `monitoring.logs=true` |
| **App runs on the host** | Listen on `0.0.0.0` and add a scrape job with `host.docker.internal` | Write logs to `app-logs/<app-name>/*.log` |

The examples below use an app called **`orders-service`**. Replace it with your app's name everywhere.

---

## Step 0: Choose a name

Pick one name and use it in every place: the Prometheus job, the container name or log folder, and the `application` tag. Using the same name everywhere is what lets you match metrics and logs in Grafana.

- Use lowercase with dashes: `orders-service`, `payment-worker`.
- Pick a free port. **Avoid 3000**, which Grafana uses, and **3100, 9090, 9100 and 12345**, which the stack uses.

---

## Java application (Spring Boot)

### 1. Add dependencies

`pom.xml`:

```xml
<dependency>
    <groupId>org.springframework.boot</groupId>
    <artifactId>spring-boot-starter-actuator</artifactId>
</dependency>
<dependency>
    <groupId>io.micrometer</groupId>
    <artifactId>micrometer-registry-prometheus</artifactId>
    <scope>runtime</scope>
</dependency>
```

Gradle: `implementation 'org.springframework.boot:spring-boot-starter-actuator'` and `runtimeOnly 'io.micrometer:micrometer-registry-prometheus'`.

### 2. Configure metrics and logs

`src/main/resources/application.yml`:

```yaml
spring:
  application:
    name: orders-service

server:
  address: 0.0.0.0
  port: 8080

# --- Metrics ---
management:
  endpoints:
    web:
      exposure:
        include: health,prometheus        # Serves /actuator/prometheus
  metrics:
    tags:
      application: ${spring.application.name}
    distribution:
      percentiles-histogram:
        http.server.requests: true       # For latency percentiles

# --- Logs (JSON lines, Spring Boot 3.4+) ---
logging:
  structured:
    format:
      console: ecs                       # In Docker: JSON to stdout
      # file: ecs                        # On the host: uncomment, together with file.name below
  # file:
  #   name: /path/to/monitoring-infrastructure/app-logs/orders-service/app.log
```

- **In Docker:** keep `console: ecs`. Alloy reads stdout.
- **On the host:** uncomment `file: ecs` and `file.name`, pointing into this repo's `app-logs/orders-service/` folder. Spring Boot creates the folder.

On Spring Boot older than 3.4, use `logstash-logback-encoder` in `logback-spring.xml` for JSON output, or just keep plain-text logs.

### 3. Check locally

```bash
curl -s http://localhost:8080/actuator/prometheus | head    # Metrics
```

Then continue with [Register with the stack](#register-with-the-stack). The metrics path is **`/actuator/prometheus`** and the port is **`8080`**.

---

## Node.js application (Express)

### 1. Install packages

```bash
npm install prom-client pino
```

### 2. Add metrics and logging

`monitoring.js`:

```js
const client = require('prom-client');
const pino = require('pino');

const APP_NAME = 'orders-service';

// --- Metrics ---
const register = new client.Registry();
register.setDefaultLabels({ app: APP_NAME });
client.collectDefaultMetrics({ register });

const httpRequests = new client.Counter({
  name: 'http_requests_total',
  help: 'Number of HTTP requests',
  labelNames: ['method', 'route', 'status'],
  registers: [register],
});

const httpDuration = new client.Histogram({
  name: 'http_request_duration_seconds',
  help: 'HTTP request duration in seconds',
  labelNames: ['method', 'route', 'status'],
  buckets: [0.005, 0.01, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5],
  registers: [register],
});

// --- Logs (JSON lines) ---
// In Docker: leave LOG_FILE unset and logs go to stdout.
// On the host: set LOG_FILE=/path/to/monitoring-infrastructure/app-logs/orders-service/app.log
const logger = process.env.LOG_FILE
  ? pino({ base: { app: APP_NAME } }, pino.destination({ dest: process.env.LOG_FILE, mkdir: true }))
  : pino({ base: { app: APP_NAME } });

// Express middleware: measures each request, logs errors
function monitor(req, res, next) {
  const end = httpDuration.startTimer();
  res.on('finish', () => {
    const route = req.route ? req.baseUrl + req.route.path : 'unmatched';
    const labels = { method: req.method, route, status: res.statusCode };
    httpRequests.inc(labels);
    end(labels);
    if (res.statusCode >= 500) logger.error({ ...labels, url: req.originalUrl }, 'request failed');
  });
  next();
}

async function metricsHandler(req, res) {
  res.set('Content-Type', register.contentType);
  res.end(await register.metrics());
}

module.exports = { register, logger, monitor, metricsHandler };
```

`app.js`:

```js
const express = require('express');
const { logger, monitor, metricsHandler } = require('./monitoring');

const app = express();
app.use(monitor);
app.get('/metrics', metricsHandler);

app.get('/orders/:id', (req, res) => {
  logger.info({ orderId: req.params.id }, 'order fetched');
  res.json({ id: req.params.id });
});

const PORT = process.env.PORT || 3001;
app.listen(PORT, '0.0.0.0', () => logger.info({ port: PORT }, 'server started'));
```

### 3. Check locally

```bash
curl -s http://localhost:3001/metrics | head
```

Then continue with [Register with the stack](#register-with-the-stack). The metrics path is **`/metrics`** and the port is **`3001`**.

---

## Register with the stack

Follow **A** if the app runs in Docker, or **B** if it runs directly on the host.

### A. App runs in Docker

**1. Join the network and opt in to log collection.** In your app's `docker-compose.yml`:

```yaml
services:
  orders-service:
    build: .
    container_name: orders-service
    ports:
      - "8080:8080"                    # 3001:3001 for the Node example
    labels:
      monitoring.logs: "true"          # Loki: collect this container's logs
    networks:
      - monitoring                     # Prometheus: reach the app by name

networks:
  monitoring:
    external: true
    name: monitoring-infrastructure_monitoring
```

```bash
docker compose up -d
```

**2. Add a scrape job** to [`prometheus/prometheus.yml`](../prometheus/prometheus.yml) in this repo:

```yaml
  - job_name: orders-service
    metrics_path: /actuator/prometheus   # Java. Remove this line for Node (/metrics is the default)
    static_configs:
      - targets: ["orders-service:8080"] # Node: "orders-service:3001"
```

**3. Reload Prometheus:**

```bash
curl -X POST http://localhost:9090/-/reload
```

Logs need no extra step: Alloy finds the labeled container within a few seconds.

### B. App runs on the host

**1. Write logs to the app's folder** in this repo: `app-logs/orders-service/app.log`.

- Java: the `logging.file.name` setting above
- Node: `LOG_FILE=/path/to/monitoring-infrastructure/app-logs/orders-service/app.log node app.js`

The folder name (`orders-service`) becomes the `app` label in Loki. To use a folder outside this repo, see `APP_LOG_DIR` in [Logs with Loki](logs.md#option-2-the-app-runs-directly-on-the-host-log-files).

**2. Make sure the app listens on `0.0.0.0`,** not only `127.0.0.1`. Both examples above already do this.

**3. Allow Prometheus through the host firewall.** If the host runs a firewall such as **ufw**, it blocks Prometheus (inside Docker) from reaching apps on the host. The scrape then fails with `context deadline exceeded`. Allow the monitoring network to reach the app's port:

```bash
# Find the monitoring network's subnet (for example 172.21.0.0/16)
docker network inspect monitoring-infrastructure_monitoring -f '{{range .IPAM.Config}}{{.Subnet}}{{end}}'

# Allow it to reach the app's port: 8080 for Java, 3001 for Node
sudo ufw allow from 172.21.0.0/16 to any port 8080 proto tcp
```

This rule only lets Docker containers on the monitoring network in, not the outside world. Apps running in Docker (path A) don't need it.

**4. Add a scrape job** to [`prometheus/prometheus.yml`](../prometheus/prometheus.yml):

```yaml
  - job_name: orders-service
    metrics_path: /actuator/prometheus         # Java. Remove this line for Node
    static_configs:
      - targets: ["host.docker.internal:8080"] # Node: "host.docker.internal:3001"
```

**5. Reload Prometheus:**

```bash
curl -X POST http://localhost:9090/-/reload
```

If the app runs on **another machine**, use that machine's IP in `targets` and make sure its firewall allows port 8080 (or 3001). For logs from another machine, see [Option 3: Push straight to Loki](logs.md#option-3-push-straight-to-loki).

---

## Verify

Work through these in order. Each step depends on the one before.

| # | Check | How | Expected |
|---|-------|-----|----------|
| 1 | App exposes metrics | `curl http://localhost:8080/actuator/prometheus` (Node: `:3001/metrics`) | Lines like `http_server_requests_seconds_count{...} 5` |
| 2 | Prometheus collects them | http://localhost:9090/targets | `orders-service` shows **UP**. A timeout on a host app usually means the firewall (step B.3). |
| 3 | Metrics are queryable | In Prometheus, run `up{job="orders-service"}` | `1` |
| 4 | Logs reach Loki | Grafana → **Explore** → **Loki**, query below | Recent log lines |
| 5 | Dashboard shows logs | Grafana → **Container Logs** dashboard | App is listed in the picker (Docker apps) |

Loki query for step 4:

```logql
{container="orders-service"}   # App in Docker
{app="orders-service"}         # App on the host (log file)
```

If a step fails, see the troubleshooting sections in [the metrics overview](connecting-apps.md#check-the-connection) and [Logs with Loki](logs.md#troubleshooting).

---

## Add dashboards

**Ready-made dashboards.** In Grafana, go to **Dashboards → New → Import** and enter the ID:

| App | Dashboard ID | Shows |
|-----|--------------|-------|
| Java (Spring Boot) | **4701** | JVM memory, GC, threads, HTTP |
| Java (Spring Boot) | **12900** | Spring Boot application statistics |
| Node.js | **11159** | Event loop, heap, CPU, requests |

**Your own dashboard.** Useful starting queries:

| Panel | Java query | Node query |
|-------|-----------|-----------|
| Requests/sec | `sum(rate(http_server_requests_seconds_count{job="orders-service"}[5m]))` | `sum(rate(http_requests_total{job="orders-service"}[5m]))` |
| p95 latency | `histogram_quantile(0.95, sum by (le) (rate(http_server_requests_seconds_bucket{job="orders-service"}[5m])))` | `histogram_quantile(0.95, sum by (le) (rate(http_request_duration_seconds_bucket{job="orders-service"}[5m])))` |
| 5xx errors/sec | `sum(rate(http_server_requests_seconds_count{job="orders-service", status=~"5.."}[5m]))` | `sum(rate(http_requests_total{job="orders-service", status=~"5.."}[5m]))` |
| Error logs/min | `sum(count_over_time({container="orders-service"} \| json \| log_level="ERROR" [1m]))` | `sum(count_over_time({container="orders-service"} \| json \| level="50" [1m]))` |

Field names differ between formats. Spring Boot's ECS format writes `"log.level":"ERROR"`, which Loki's `json` parser turns into `log_level`. pino writes `"level":50` (`50` = error, `40` = warn, `30` = info). To make pino write text, add `formatters: { level: (label) => ({ level: label }) }` to its options and filter with `level="error"`.

To keep a dashboard in this repo, export it (**Share → Export → Save to file**) into [`grafana/dashboards/`](../grafana/dashboards/) and commit it.

---

## Onboarding checklist

Copy this into your ticket or PR:

```markdown
- [ ] Chose app name: `______` and port: `____`
- [ ] Added metrics library (Micrometer / prom-client)
- [ ] Metrics endpoint responds (`/actuator/prometheus` or `/metrics`)
- [ ] App logs JSON (stdout in Docker, `app-logs/<app>/` on the host)
- [ ] Docker only: container is on the `monitoring` network with label `monitoring.logs=true`
- [ ] Added scrape job to `prometheus/prometheus.yml` and reloaded Prometheus
- [ ] Target is UP at http://localhost:9090/targets
- [ ] Logs visible in Grafana Explore (Loki)
- [ ] Dashboard imported or created and saved to `grafana/dashboards/`
```
