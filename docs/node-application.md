# Node.js Application

This page shows how to make a Node.js application expose metrics for Prometheus using [`prom-client`](https://github.com/siimon/prom-client). For how Prometheus finds the application, see [the overview](connecting-apps.md).

## 1. Install

```bash
npm install prom-client
```

## 2. Create a metrics module

`metrics.js`:

```js
const client = require('prom-client');

const register = new client.Registry();

// Added as a label on every metric
register.setDefaultLabels({ app: 'orders-service' });

// Node.js process metrics: CPU, memory, event loop lag, GC, handles
client.collectDefaultMetrics({ register });

// Counter: only goes up
const httpRequests = new client.Counter({
  name: 'http_requests_total',
  help: 'Number of HTTP requests',
  labelNames: ['method', 'route', 'status'],
  registers: [register],
});

// Histogram: request durations, used for latency percentiles
const httpDuration = new client.Histogram({
  name: 'http_request_duration_seconds',
  help: 'HTTP request duration in seconds',
  labelNames: ['method', 'route', 'status'],
  buckets: [0.005, 0.01, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5],
  registers: [register],
});

// Gauge: a value that goes up and down
const pendingOrders = new client.Gauge({
  name: 'orders_pending',
  help: 'Orders waiting to be processed',
  registers: [register],
});

const ordersCreated = new client.Counter({
  name: 'orders_created_total',
  help: 'Number of orders created',
  labelNames: ['channel'],
  registers: [register],
});

module.exports = { register, httpRequests, httpDuration, pendingOrders, ordersCreated };
```

## 3a. Express app

```js
const express = require('express');
const { register, httpRequests, httpDuration, ordersCreated, pendingOrders } = require('./metrics');

const app = express();

// Measure every request
app.use((req, res, next) => {
  const end = httpDuration.startTimer();
  res.on('finish', () => {
    // Use the route pattern (/orders/:id), not the real URL (/orders/123),
    // so each order ID doesn't create a new time series
    const route = req.route ? req.baseUrl + req.route.path : 'unmatched';
    const labels = { method: req.method, route, status: res.statusCode };
    httpRequests.inc(labels);
    end(labels);
  });
  next();
});

// The endpoint Prometheus calls
app.get('/metrics', async (req, res) => {
  res.set('Content-Type', register.contentType);
  res.end(await register.metrics());
});

app.post('/orders', async (req, res) => {
  pendingOrders.inc();
  try {
    await createOrder(req.body);
    ordersCreated.inc({ channel: 'web' });
    res.status(201).end();
  } finally {
    pendingOrders.dec();
  }
});

// 0.0.0.0 so Prometheus in Docker can connect
app.listen(3001, '0.0.0.0');
```

Check the endpoint: `curl http://localhost:3001/metrics`

## 3b. App without an HTTP server

For workers, consumers or scripts that don't serve HTTP, start a small server just for metrics:

```js
const http = require('http');
const { register } = require('./metrics');

http.createServer(async (req, res) => {
  if (req.url === '/metrics') {
    res.setHeader('Content-Type', register.contentType);
    res.end(await register.metrics());
  } else {
    res.statusCode = 404;
    res.end();
  }
}).listen(9464, '0.0.0.0');
```

Time work in the worker with a histogram:

```js
const end = jobDuration.startTimer();
try {
  await processJob(job);
  jobsProcessed.inc({ status: 'success' });
} catch (err) {
  jobsProcessed.inc({ status: 'error' });
} finally {
  end();
}
```

## 4. Map it in Prometheus

In `prometheus/prometheus.yml`:

```yaml
  - job_name: orders-service
    static_configs:
      - targets: ["host.docker.internal:3001"]
```

`metrics_path` defaults to `/metrics`, so it can be left out. Then reload:

```bash
curl -X POST http://localhost:9090/-/reload
```

Don't use port 3000 for your app on this machine: Grafana already uses it.

## Useful queries

| What | Query |
|------|-------|
| Requests per second by route | `sum by (route) (rate(http_requests_total{job="orders-service"}[5m]))` |
| 95th percentile latency | `histogram_quantile(0.95, sum by (le) (rate(http_request_duration_seconds_bucket{job="orders-service"}[5m])))` |
| 5xx error rate | `sum(rate(http_requests_total{job="orders-service", status=~"5.."}[5m]))` |
| Event loop lag | `nodejs_eventloop_lag_seconds{job="orders-service"}` |
| Memory (resident) | `process_resident_memory_bytes{job="orders-service"}` |

For a ready-made Node.js dashboard, import Grafana dashboard ID **11159** (NodeJS Application Dashboard) in **Dashboards → New → Import**.

## Cluster mode and multiple processes

With PM2 cluster mode or Node's `cluster` module, each worker has its own counters, so scraping one port shows only one worker. Either:

- give each worker its own metrics port and list each one as a target, or
- use `prom-client`'s `AggregatorRegistry` in the primary process to combine all workers into one `/metrics` response.

## Running the app in Docker

If the Node app runs in a container, put it on the stack's network and use the container name as the target:

```yaml
# In your application's docker-compose.yml
services:
  orders-service:
    image: orders-service:latest
    container_name: orders-service
    networks: [monitoring]

networks:
  monitoring:
    external: true
    name: monitoring-infrastructure_monitoring
```

Prometheus target: `orders-service:3001`
