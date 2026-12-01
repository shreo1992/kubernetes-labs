# Lab 04 - ConfigMap and Secret: Env Vars vs Mounted Files

## Goal

Move configuration out of the image: feed a Pod settings from a ConfigMap and credentials
from a Secret, both as environment variables and as a mounted file, and watch the mounted
file update while the Pod is running.

## What gets created

| Resource | Name | Content |
|----------|------|---------|
| ConfigMap | `payment-config` | `APP_ENV=staging`, `MAX_RETRIES=5`, `gateway.properties` file |
| Secret | `payment-secret` | `API_KEY` (demo value) |
| Pod | `config-demo-pod` | `busybox:1.36`, prints values then `sleep 3600` |

The Pod gets `APP_ENV` (ConfigMap) and `API_KEY` (Secret) as env vars, and the whole
ConfigMap mounted read-only at `/etc/config`.

## Env vars vs volume

| | Environment variable | Mounted file |
|---|---|---|
| Read | once, at container start | on every read |
| Picks up ConfigMap changes | no - needs a restart | yes, within about a minute |

## How the live update works

```
/etc/config/
├── ..2026_12_01_09_00_00.123456789/   # real files
├── ..data -> ..2026_12_01_09_00_00.123456789
└── gateway.properties -> ..data/gateway.properties
```

On update the kubelet writes a new timestamped directory and swaps the `..data` symlink in a
single atomic rename. A `subPath` mount bypasses this mechanism and is never updated.

## Walkthrough

```bash
kubectl apply -f manifest.yaml
kubectl logs config-demo-pod
kubectl exec config-demo-pod -- ls -la /etc/config

kubectl patch configmap payment-config --type merge -p \
  '{"data":{"gateway.properties":"timeout.connect=3000\ntimeout.read=10000\nlog.level=INFO\n"}}'
sleep 60
kubectl exec config-demo-pod -- cat /etc/config/gateway.properties   # new values
kubectl exec config-demo-pod -- printenv APP_ENV                     # still the old value
```

## What CI verifies

- Logs contain both injected values and the file contents
- `..data` and `gateway.properties` are symlinks
- After patching the ConfigMap, the mounted file changes with **0 restarts**
- The env var keeps its original value

## Key takeaways

- Secrets are base64-encoded, not encrypted; protect them with RBAC and encryption at rest.
- `kubectl logs` will keep showing the old content - the container printed it only once.
