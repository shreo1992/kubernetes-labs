# Lab 01 - Sidecar Container and Health Probes

## Goal

Run an application container and a log-streaming sidecar in a single Pod, sharing a volume,
with the application protected by **startup**, **liveness** and **readiness** probes.

## What gets created

| Resource | Name | Notes |
|----------|------|-------|
| Namespace | `lab-01` | |
| Pod | `transactional-processor` | two containers, one `emptyDir` volume |
| Volume | `shared-logs` (`emptyDir`) | mounted at `/var/log/app` in both containers |
| Container | `app-worker` (`busybox:1.36`) | creates `ready.txt`, writes a line to `transactions.log` every 2s |
| Container | `log-sidecar` (`busybox:1.36`) | `tail -f /var/log/app/transactions.log` |

```
┌──────────────── Pod: transactional-processor ────────────────┐
│  app-worker ──writes──▶  /var/log/app  ◀──reads── log-sidecar │
│  (probes: test -f ready.txt)   emptyDir        (tail -f → stdout)
└──────────────────────────────────────────────────────────────┘
```

## Probe design

| Probe | Settings | Why |
|-------|----------|-----|
| startup | every 2s, 15 failures | Gives the app up to 30s to start; the other probes wait for it |
| readiness | every 3s, 1 failure | Fast, so READY drops to `1/2` within seconds - no restart |
| liveness | every 10s, 6 failures | Slow (~60s), leaving time to restore the file before a restart |

All three run `test -f /var/log/app/ready.txt`.

## Walkthrough

```bash
kubectl apply -f manifest.yaml
kubectl get pod transactional-processor -n lab-01 -w            # wait for 2/2 Running

# What the sidecar shows
kubectl logs transactional-processor -c log-sidecar -n lab-01

# Break readiness -> READY 1/2 (no restart)
kubectl exec transactional-processor -c app-worker -n lab-01 -- rm /var/log/app/ready.txt

# Restore within ~60s -> READY 2/2
kubectl exec transactional-processor -c app-worker -n lab-01 -- touch /var/log/app/ready.txt
```

## What CI verifies

- Pod reaches Ready with both containers ready
- Sidecar output contains transaction lines written by the other container
- Removing `ready.txt` makes the Pod NotReady; recreating it restores Ready
- The `app-worker` restart count stays at `0` (readiness, not liveness, reacted)

## Key takeaways

- A bare Pod keeps its exact name; a Deployment adds a hash suffix.
- Readiness failure removes a Pod from Service endpoints; liveness failure restarts the container.
- The sidecar waits for the log file because containers in a Pod start concurrently.
