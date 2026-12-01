# Kubernetes Labs

[![Kubernetes Labs](https://github.com/shreo1992/kubernetes-labs/actions/workflows/labs.yml/badge.svg)](https://github.com/shreo1992/kubernetes-labs/actions/workflows/labs.yml)

Seven hands-on Kubernetes labs covering the day-to-day work of running workloads in production:
health checks, zero-downtime releases, networking, configuration, persistent storage,
multi-tenancy/RBAC, and incident troubleshooting.

Every lab is **tested end-to-end in CI**: GitHub Actions spins up a fresh
[kind](https://kind.sigs.k8s.io/) cluster per lab, applies the manifests, and runs a script that
proves the behaviour (a Pod going NotReady, a rollout stalling, data surviving a Pod kill,
an RBAC check returning `no`, and so on). Manifests are also validated with
`kubeconform` and the scripts with `shellcheck`.

## Labs

| # | Lab | What it demonstrates |
|---|-----|----------------------|
| 01 | [Sidecar & probes](labs/01-sidecar-and-probes) | Multi-container Pod sharing an `emptyDir`; startup, readiness and liveness probes |
| 02 | [Rolling update & rollback](labs/02-rolling-update-and-rollback) | `maxSurge`/`maxUnavailable` for zero downtime, a broken release, `rollout undo` |
| 03 | [Service, DNS & Ingress](labs/03-service-dns-and-ingress) | ClusterIP Service, in-cluster DNS names, host/path routing with ingress-nginx |
| 04 | [ConfigMap & Secret](labs/04-configmap-and-secret) | Env vars vs mounted files, live config reload via the `..data` symlink swap |
| 05 | [PostgreSQL on a PVC](labs/05-postgres-persistent-storage) | Dynamic provisioning, `Recreate` strategy, data surviving Pod deletion |
| 06 | [Multi-tenant RBAC & quotas](labs/06-multi-tenant-rbac-and-quotas) | LimitRange, ResourceQuota, least-privilege Role, `kubectl auth can-i` |
| 07 | [Troubleshooting a broken Deployment](labs/07-troubleshooting-broken-deployment) | Triage of three chained faults: ImagePullBackOff, OOMKilled, failing readiness |

## Repository layout

```
.
├── .github/workflows/labs.yml   # lint + one kind cluster per lab (matrix)
├── kind-config.yaml             # cluster config used in CI (ingress-ready node)
├── scripts/lib.sh               # shared test helpers
└── labs/
    └── NN-lab-name/
        ├── README.md            # goal, walkthrough, key concepts
        ├── manifest.yaml        # the resources, commented step by step
        └── test.sh              # automated end-to-end verification
```

## Run a lab locally

Requirements: Docker, [kind](https://kind.sigs.k8s.io/docs/user/quick-start/#installation), `kubectl`.

```bash
kind create cluster --name labs --config kind-config.yaml
bash labs/02-rolling-update-and-rollback/test.sh
kind delete cluster --name labs
```

Each lab README also lists the manual commands so you can walk through it step by step
on any cluster (kind, k3s, minikube, or a managed service).

## CI pipeline

```
push / PR / weekly schedule
        │
        ▼
  lint: kubeconform (strict) + shellcheck
        │
        ▼
  matrix: 7 parallel jobs ── each: create kind cluster → apply → assert → debug dump on failure
```

## Author

**Shrief Elshorbagy** - Senior Linux Administrator moving into DevOps / Platform Engineering.
RHCE · RHCSA · CompTIA Linux+
