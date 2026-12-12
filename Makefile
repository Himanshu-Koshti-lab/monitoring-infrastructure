.PHONY: deploy secrets port-forward grafana-password status undeploy

# Kubernetes (kind). The Docker Compose stack is run with ./monitoring.sh instead.
# One stack per cluster, in infra-dev: it watches the dev namespaces (docs/kubernetes.md).
ENV ?= dev
NS := infra-$(ENV)
OVERLAY := deploy/overlays/$(ENV)
ifeq ($(wildcard $(OVERLAY)/kustomization.yaml),)
$(error No overlay for ENV=$(ENV) (the monitoring stack is one per cluster: dev only))
endif
GRAFANA_PORT ?= 8105
PROMETHEUS_PORT ?= 8106
# Some config files are shared with the Compose stack (loki/, grafana/), outside deploy/.
KUSTOMIZE := kubectl kustomize --load-restrictor LoadRestrictionsNone
SHELL := /bin/bash

## Deploy (or update) the stack in infra-dev
deploy: secrets
	$(KUSTOMIZE) $(OVERLAY) | kubectl apply -f -
	for d in prometheus loki alloy grafana; do kubectl -n $(NS) rollout status deploy/$$d --timeout=180s || exit 1; done
	kubectl -n $(NS) rollout status ds/node-exporter --timeout=120s
	@echo "Now: make port-forward  ->  Grafana http://localhost:$(GRAFANA_PORT)  Prometheus http://localhost:$(PROMETHEUS_PORT)"

## Grafana admin login: generated once, kept in the Secret grafana-admin (never printed; `make grafana-password`)
secrets:
	@kubectl get ns $(NS) >/dev/null 2>&1 || kubectl apply -f $(OVERLAY)/namespace.yaml >/dev/null
	@kubectl -n $(NS) get secret grafana-admin >/dev/null 2>&1 || \
	  kubectl -n $(NS) create secret generic grafana-admin \
	    --from-literal=GF_SECURITY_ADMIN_USER=admin \
	    --from-literal=GF_SECURITY_ADMIN_PASSWORD="$$(openssl rand -base64 18)" >/dev/null && \
	  echo "Secret grafana-admin ready (user admin)"

## Grafana and Prometheus on localhost (Ctrl-C to stop)
port-forward:
	kubectl -n $(NS) port-forward svc/grafana $(GRAFANA_PORT):3000 & \
	kubectl -n $(NS) port-forward svc/prometheus $(PROMETHEUS_PORT):9090 & \
	trap 'kill $$(jobs -p)' EXIT; wait

## Show the Grafana admin password
grafana-password:
	@kubectl -n $(NS) get secret grafana-admin -o jsonpath='{.data.GF_SECURITY_ADMIN_PASSWORD}' | base64 -d; echo

## Scrape targets and their health
status:
	kubectl -n $(NS) get pods -l 'app in (prometheus,loki,alloy,grafana,node-exporter)'
	kubectl -n $(NS) exec deploy/prometheus -- wget -qO- 'http://localhost:9090/api/v1/targets?state=active' | \
	  jq -r '.data.activeTargets[] | [.labels.job, (.labels.namespace // "-"), (.labels.app // .labels.node // "-"), .health] | @tsv' | sort | column -t

## Remove the stack, its data volumes included. The shared namespace stays.
undeploy:
	$(KUSTOMIZE) deploy/base | sed 's/NAMESPACE/$(NS)/' | kubectl -n $(NS) delete --ignore-not-found -f -
	kubectl -n $(NS) delete secret grafana-admin --ignore-not-found
