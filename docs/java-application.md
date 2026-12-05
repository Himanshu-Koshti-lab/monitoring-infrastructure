# Java Application

This page shows how to make a Java application expose metrics for Prometheus. For how Prometheus finds the application, see [the overview](connecting-apps.md).

- **Spring Boot:** use Micrometer through Spring Boot Actuator. This is the easiest route.
- **Plain Java:** use the official Prometheus Java client.

---

## Option A: Spring Boot (Micrometer)

### 1. Add dependencies

**Maven** (`pom.xml`):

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

**Gradle** (`build.gradle`):

```groovy
implementation 'org.springframework.boot:spring-boot-starter-actuator'
runtimeOnly 'io.micrometer:micrometer-registry-prometheus'
```

Spring Boot manages the versions, so none are needed.

### 2. Expose the endpoint

`src/main/resources/application.yml`:

```yaml
spring:
  application:
    name: orders-service

server:
  address: 0.0.0.0          # Listen on all interfaces so Prometheus in Docker can connect
  port: 8080

management:
  endpoints:
    web:
      exposure:
        include: health,prometheus
  metrics:
    tags:
      application: ${spring.application.name}   # Added as a label on every metric
    distribution:
      percentiles-histogram:
        http.server.requests: true             # Needed for latency percentiles in Grafana
```

Start the app and check the endpoint:

```bash
curl http://localhost:8080/actuator/prometheus
```

You get JVM memory, garbage collection, threads, CPU and HTTP request metrics with no extra code.

### 3. Add your own metrics

Inject `MeterRegistry` and register metrics once, for example in the constructor:

```java
import io.micrometer.core.instrument.Counter;
import io.micrometer.core.instrument.MeterRegistry;
import io.micrometer.core.instrument.Timer;
import org.springframework.stereotype.Service;

import java.util.concurrent.atomic.AtomicInteger;

@Service
public class OrderService {

    private final Counter ordersCreated;
    private final Timer paymentTimer;
    private final AtomicInteger pendingOrders;

    public OrderService(MeterRegistry registry) {
        // Counter: only goes up. Exported as orders_created_total
        this.ordersCreated = Counter.builder("orders.created")
                .description("Number of orders created")
                .tag("channel", "web")
                .register(registry);

        // Timer: measures duration. Exported as payment_duration_seconds_*
        this.paymentTimer = Timer.builder("payment.duration")
                .description("Time taken to process a payment")
                .publishPercentileHistogram()
                .register(registry);

        // Gauge: a value that goes up and down. Exported as orders_pending
        this.pendingOrders = registry.gauge("orders.pending", new AtomicInteger(0));
    }

    public void createOrder(Order order) {
        pendingOrders.incrementAndGet();
        try {
            paymentTimer.record(() -> processPayment(order));
            ordersCreated.increment();
        } finally {
            pendingOrders.decrementAndGet();
        }
    }
}
```

Micrometer converts dotted names to Prometheus style: `orders.created` becomes `orders_created_total`.

You can also time a method with `@Timed("orders.lookup")`. This needs an `io.micrometer.core.aop.TimedAspect` bean and `spring-boot-starter-aop`.

### 4. Map it in Prometheus

In `prometheus/prometheus.yml`:

```yaml
  - job_name: orders-service
    metrics_path: /actuator/prometheus
    static_configs:
      - targets: ["host.docker.internal:8080"]
```

Then reload: `curl -X POST http://localhost:9090/-/reload`

### Useful queries

| What | Query |
|------|-------|
| Requests per second by endpoint | `sum by (uri) (rate(http_server_requests_seconds_count{job="orders-service"}[5m]))` |
| 95th percentile latency | `histogram_quantile(0.95, sum by (le) (rate(http_server_requests_seconds_bucket{job="orders-service"}[5m])))` |
| 5xx error rate | `sum(rate(http_server_requests_seconds_count{job="orders-service", status=~"5.."}[5m]))` |
| Heap used | `sum(jvm_memory_used_bytes{job="orders-service", area="heap"})` |
| Orders created per minute | `rate(orders_created_total[5m]) * 60` |

For a ready-made JVM dashboard, import Grafana dashboard ID **4701** (JVM Micrometer) in **Dashboards → New → Import**.

---

## Option B: Plain Java (Prometheus Java client)

### 1. Add dependencies

**Maven:**

```xml
<properties>
    <prometheus.version>1.3.1</prometheus.version>
</properties>

<dependencies>
    <dependency>
        <groupId>io.prometheus</groupId>
        <artifactId>prometheus-metrics-core</artifactId>
        <version>${prometheus.version}</version>
    </dependency>
    <dependency>
        <groupId>io.prometheus</groupId>
        <artifactId>prometheus-metrics-instrumentation-jvm</artifactId>
        <version>${prometheus.version}</version>
    </dependency>
    <dependency>
        <groupId>io.prometheus</groupId>
        <artifactId>prometheus-metrics-exporter-httpserver</artifactId>
        <version>${prometheus.version}</version>
    </dependency>
</dependencies>
```

Check [Maven Central](https://central.sonatype.com/artifact/io.prometheus/prometheus-metrics-core) for the latest version.

### 2. Register metrics and start the endpoint

```java
import io.prometheus.metrics.core.metrics.Counter;
import io.prometheus.metrics.core.metrics.Gauge;
import io.prometheus.metrics.core.metrics.Histogram;
import io.prometheus.metrics.exporter.httpserver.HTTPServer;
import io.prometheus.metrics.instrumentation.jvm.JvmMetrics;

public class App {

    static final Counter JOBS_PROCESSED = Counter.builder()
            .name("jobs_processed_total")
            .help("Number of jobs processed")
            .labelNames("status")
            .register();

    static final Histogram JOB_DURATION = Histogram.builder()
            .name("job_duration_seconds")
            .help("Time taken to process a job")
            .register();

    static final Gauge QUEUE_SIZE = Gauge.builder()
            .name("job_queue_size")
            .help("Jobs waiting in the queue")
            .register();

    public static void main(String[] args) throws Exception {
        JvmMetrics.builder().register();   // JVM memory, GC, threads

        HTTPServer server = HTTPServer.builder()
                .port(9400)                // Serves http://0.0.0.0:9400/metrics
                .buildAndStart();

        while (true) {
            QUEUE_SIZE.set(queue.size());
            long start = System.nanoTime();
            try {
                processNextJob();
                JOBS_PROCESSED.labelValues("success").inc();
            } catch (Exception e) {
                JOBS_PROCESSED.labelValues("error").inc();
            } finally {
                JOB_DURATION.observe((System.nanoTime() - start) / 1e9);
            }
        }
    }
}
```

Check the endpoint: `curl http://localhost:9400/metrics`

### 3. Map it in Prometheus

```yaml
  - job_name: job-worker
    static_configs:
      - targets: ["host.docker.internal:9400"]
```

`metrics_path` defaults to `/metrics`, so it can be left out.

---

## Running the app in Docker

If the Java app runs in a container, put it on the stack's network and use the container name as the target:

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

Prometheus target: `orders-service:8080`
