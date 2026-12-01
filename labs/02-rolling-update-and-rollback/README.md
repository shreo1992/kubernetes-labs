# Lab 02 - Zero-Downtime Rolling Update and Rollback

## Goal

Run a web app with several replicas, ship a new version without downtime, survive a broken
release, and roll back to the last good version.

## What gets created

`Deployment/web-store` in `default`:

- `replicas: 4`, `revisionHistoryLimit: 5`
- `RollingUpdate` with `maxSurge: 1` and `maxUnavailable: 0`
- container `nginx` (`nginx:1.24-alpine`), port 80, requests `50m` CPU / `64Mi` memory
- HTTP readiness probe on `/` port 80

## Why these settings matter

| Setting | Effect |
|---------|--------|
| `maxSurge: 1` | At most 5 Pods exist during an update |
| `maxUnavailable: 0` | A healthy Pod is removed only after its replacement is Ready |
| readiness probe | Defines "Ready", so the rollout waits for nginx to actually serve |

Together: a bad image costs **one** stuck Pod, while all 4 healthy Pods keep serving.

## Walkthrough

```bash
kubectl apply -f manifest.yaml
kubectl rollout status deployment/web-store

# 1. Release v2
kubectl set image deployment/web-store nginx=nginx:1.25-alpine
kubectl annotate deployment/web-store kubernetes.io/change-cause="v2: nginx:1.25-alpine" --overwrite
kubectl rollout status deployment/web-store

# 2. Broken release
kubectl set image deployment/web-store nginx=nginx:non-existent-tag-broken
kubectl annotate deployment/web-store kubernetes.io/change-cause="v3: broken tag" --overwrite
kubectl get pods -l app=web-store        # 1 Pod in ImagePullBackOff, 4 still Running

# 3. Inspect history and roll back
kubectl rollout history deployment/web-store
kubectl rollout undo deployment/web-store            # or --to-revision=2
kubectl rollout status deployment/web-store
```

## What CI verifies

- v1 and v2 roll out with 4/4 ready
- The broken rollout times out, a Pod is in `ImagePullBackOff`, and ready replicas stay at **4**
- `rollout undo` restores `nginx:1.25-alpine` with 4/4 ready

## Key takeaways

- `rollout undo` re-applies the previous ReplicaSet's template; it reappears as a new revision number.
- `revisionHistoryLimit` controls how far back you can roll.
- `change-cause` annotations make `rollout history` readable during an incident.
