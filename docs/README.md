# Monitoring Infrastructure documentation

Start with the [README](../README.md) to run the stack. Each page below covers **one topic**. Pick the group that fits what you're doing.

## Using the stack

| Page | Read it to… |
|---|---|
| [Getting started](getting-started.md) | start the stack and find each service |
| [Kubernetes](kubernetes.md) | run it in the kind cluster, watching the dev namespaces, and onboard an app there |

## Connecting your application

| Page | Read it to… |
|---|---|
| [Onboarding](onboarding.md) | connect a Java or Node.js app's metrics and logs, step by step (**start here**) |
| [Connecting apps](connecting-apps.md) | understand how Prometheus finds an app, and check the connection |
| [Java application](java-application.md) | expose metrics from Spring Boot or plain Java |
| [Node.js application](node-application.md) | expose metrics from Express or plain Node |
| [Logs with Loki](logs.md) | get your logs in, query them with LogQL, fix problems |

## Running the stack

| Page | Read it to… |
|---|---|
| [Configuration](configuration.md) | look up any setting and which file holds it (the only list of them) |
| [Operations](operations.md) | add scrape targets and dashboards, stop the stack, delete data |
| [Development](development.md) | find your way around the repository, cut a release |

## How these pages are organised

The pages follow the SOLID principles, applied to writing:

- **Single responsibility.** Each page covers one topic. Facts don't repeat: a setting is described only in
  [configuration.md](configuration.md). Other pages link to it.
- **Open for extension.** A new feature gets a new page and a new row above, so existing pages don't need rewriting.
- **Same shape everywhere.** Every page opens with what it covers, then gives steps or tables, then a *See also* line.
- **Separate audiences.** People running the stack and teams connecting an app each have their own group.
- **Depend on the source of truth.** Pages describe behaviour and link to the reference pages; they don't copy
  defaults that could drift.

Screenshots are in [images/](images/).
