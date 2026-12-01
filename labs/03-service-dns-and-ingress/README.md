# Lab 03 - Service, In-Cluster DNS and Ingress

## Goal

Expose a backend inside the cluster with a Service, reach it by its DNS name, and route
external HTTP traffic to it with an Ingress.

## What gets created

| Resource | Name | Details |
|----------|------|---------|
| Deployment | `order-backend` | 2 replicas, `hashicorp/http-echo:0.2.3`, port 5678 |
| Service | `order-service` | `ClusterIP`, port 80 → targetPort 5678, selector `app: order-backend` |
| Ingress | `api-gateway-ingress` | host `api.localdev.me`, path `/orders` (`Prefix`) → `order-service:80` |

```
client ──▶ Ingress controller ──(Host: api.localdev.me, /orders)──▶ Service order-service:80
                                                                      │  load-balances
                                                          ┌───────────┴───────────┐
                                                      Pod :5678               Pod :5678
```

## Walkthrough

```bash
kubectl apply -f manifest.yaml

# 1. Two endpoints, one per Pod
kubectl get endpoints order-service

# 2. DNS from inside the cluster
kubectl run curl-test --rm -it --restart=Never --image=curlimages/curl -- \
  sh -c 'curl -s http://order-service; curl -s http://order-service.default.svc.cluster.local'

# 3. Ingress rules (needs an ingress controller to get an ADDRESS)
kubectl describe ingress api-gateway-ingress
curl -H "Host: api.localdev.me" http://<ingress-address>/orders
```

`*.localdev.me` resolves to `127.0.0.1`, which makes it handy for local clusters.

## What CI verifies

CI installs **ingress-nginx** into kind and marks it as the default IngressClass, then checks:

- the Service has exactly 2 endpoints
- `curl http://order-service` and the FQDN both return `Hello from Order Backend Service!`
- `GET http://localhost/orders` with `Host: api.localdev.me` is routed to the backend from **outside** the cluster
- a path outside `/orders` returns 404

## Key takeaways

- The short name works only from the same namespace; other namespaces need at least `order-service.default`.
- Endpoints only list Pods that match the selector **and** are Ready.
- An Ingress without a controller is just stored configuration.
