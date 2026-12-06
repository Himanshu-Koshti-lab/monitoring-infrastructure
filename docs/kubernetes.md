# Running in Kubernetes (kind)

The same stack as the Docker Compose one, in the kind cluster `learn`: **one instance, in `infra-dev`**, watches
every environment (`dev`, `qa` and `prod`, in the namespaces `infra-<env>` and `product-<env>`).

```bash
make deploy          # namespace objects, Secret grafana-admin, then the stack; waits until it is ready
make port-forward    # Grafana http://localhost:8105   Prometheus http://localhost:8106
make grafana-password  # Grafana login: admin / this password (generated once, kept in the Secret)
make status          # pods, and every scrape target with its health
```

`make deploy ENV=qa` stops with an error: there is only a dev overlay, because one stack per cluster is enough.

## What it collects

| | How | Needs from an app |
|---|---|---|
| **Logs** of every pod | Alloy reads them through the Kubernetes API (like `kubectl logs`) | Nothing. Log to stdout |
| **CPU and memory** of every container | Prometheus reads cAdvisor in each node's kubelet | Nothing |
| **Node** CPU, memory, disk | Node Exporter: one pod per node on a real cluster; on kind one pod, for the machine (below) | Nothing |
| **App metrics** (JVM, HTTP, database pool) | Prometheus scrapes pods with the annotation `prometheus.io/scrape: "true"` | An endpoint and three annotations, below |

Every series and every log line gets the labels `namespace`, `pod`, `app`, `env` (`dev`/`qa`/`prod`) and `group`
(`infra`/`product`); `env` and `group` come from the namespace name. `app` is the pod label
`app.kubernetes.io/name`, else `app`.

Grafana opens on the **Kubernetes apps** dashboard (folder *Kubernetes*): pick an environment, a namespace or an
app; it shows memory and CPU, the app metrics and the logs. *Node Overview* and *Container Logs* are in the
*Infrastructure* folder.

![Kubernetes apps dashboard, every environment](images/grafana-kubernetes-apps.png)

| Only prod | Logs of qa and prod |
|---|---|
| ![Kubernetes apps, prod](images/grafana-kubernetes-apps-prod.png) | ![Logs filtered by environment](images/grafana-kubernetes-logs.png) |

### Node Exporter on kind

A kind node is a Docker container on your machine, and every node shares the machine's kernel, so Node Exporter
would report the same CPU, memory and disk on each. The dev overlay therefore runs **one** pod, on the control-plane
node: *Node Overview* shows your machine (instance `learn-control-plane`). Per-container and per-pod usage comes from
cAdvisor and needs no Node Exporter. On a real cluster, drop the `nodeSelector` patch from the overlay: there every
node is its own machine.

## Onboarding an app

1. Serve metrics: Spring Boot `/actuator/prometheus` (add `micrometer-registry-prometheus` and expose
   `prometheus`, see [java-application.md](java-application.md)); Node.js `/metrics` with `prom-client`
   ([node-application.md](node-application.md)). The path must answer without a login.
2. Annotate the pod template in the app's Deployment:

   ```yaml
   template:
     metadata:
       annotations:
         prometheus.io/scrape: "true"
         prometheus.io/port: "8080"
         prometheus.io/path: /actuator/prometheus   # default /metrics
   ```
3. Deploy. Within a minute the app is a target (`make status`), and its panels fill in.

No scrape job to add and nothing to restart in the stack. Logs need nothing at all.

### Network policies

Each namespace only accepts connections from its own environment (`allow-same-environment`). The policy
`allow-monitoring`, in every environment's `namespace.yaml`, adds one exception: pods labelled `app=prometheus` in
`infra-dev` may connect. So this one Prometheus reaches qa and prod, while nothing else in dev can. Logs and
container metrics don't go through the pod network at all.

## Layout

| File | |
|---|---|
| `deploy/base/prometheus.yaml`, `prometheus.yml` | Prometheus (2 Gi volume, 7 days or 1.5 GB) and its config: the `pods` and `cadvisor` jobs |
| `deploy/base/alloy.yaml`, `config.alloy` | Alloy, one Deployment for the whole cluster |
| `deploy/base/loki.yaml` | Loki (2 Gi volume). Config: `loki/loki-config.yml`, shared with Compose |
| `deploy/base/grafana.yaml`, `dashboards.yml`, `dashboards/` | Grafana (1 Gi volume). Data sources: `grafana/provisioning/datasources/`, shared with Compose |
| `deploy/base/node-exporter.yaml` | Node Exporter DaemonSet: one pod per node. The kind overlay pins it to the control-plane node, so one pod |
| `deploy/overlays/dev/` | Namespace `infra-dev` and its shared objects (network policies, quota), the same in every infra repo |

Permissions: Prometheus may list pods and nodes and read `nodes/metrics`, and Alloy may list pods and read
`pods/log`, cluster-wide and read-only. Neither gets `nodes/proxy`, exec or Secrets.

Memory: about 600 MiB in use and 870 Mi requested, measured on kind (in use: Grafana ~300, Prometheus ~100, Loki ~100,
Alloy ~70, Node Exporter ~10). The apps' own metrics add ~5 MiB per Java pod (~18 for Red Skull).

## Troubleshooting

| Symptom | Check |
|---|---|
| An app isn't a target | Its pod has `prometheus.io/scrape: "true"`? `kubectl get pod <pod> -o jsonpath='{.metadata.annotations}'` |
| Target DOWN, `context deadline exceeded` | The namespace lacks `allow-monitoring`: re-apply its `namespace.yaml` (`make deploy` of any repo of that environment) |
| Target DOWN, 401/403/404 | The path needs a login, or isn't exposed: `kubectl -n <ns> exec deploy/<app> -- wget -qO- localhost:<port><path> \| head` |
| No logs of a namespace | `kubectl -n infra-dev logs deploy/alloy`, then `{namespace="<ns>"}` in Grafana Explore |
| A Prometheus config change | `make deploy`, then `kubectl -n infra-dev exec deploy/prometheus -- wget -qO- --post-data= localhost:9090/-/reload` |
