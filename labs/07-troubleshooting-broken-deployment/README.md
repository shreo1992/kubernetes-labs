# Lab 07 - Troubleshooting a Broken Deployment

## Scenario

It is midnight and alerts are firing. `Deployment/broken-workload` (label
`app: core-api-service`, 3 replicas) is running in `default`, and nothing works.
Find every fault and bring it to **3/3 Running and Ready** without changing its name,
replica count or labels.

There are **three separate faults**; each one only appears once the previous one is fixed.

> Try it yourself first: `kubectl apply -f broken.yaml`, then triage.
> The comments in `broken.yaml` and the section below are spoilers.

## Triage routine

```bash
kubectl get pods -l app=core-api-service -o wide
kubectl describe pod <pod>                    # Last State, Exit Code, Events
kubectl get events --sort-by=.lastTimestamp | tail -20
kubectl logs <pod> --previous                 # output of the crashed container
kubectl get deploy broken-workload -o jsonpath='{.spec.template.spec.containers[0]}'
```

| Symptom | Usual cause |
|---------|-------------|
| `ImagePullBackOff` / `ErrImagePull` | wrong image name or tag |
| `CrashLoopBackOff` + `OOMKilled`, exit 137 | memory limit too low |
| `CrashLoopBackOff` + exit 127 | command not found |
| `Running` but `0/1` Ready | readiness probe pointing at the wrong port/path |
| `Pending` | requests too large, nodeSelector or taints |

## Solution (spoilers)

<details>
<summary>Show the three faults</summary>

| # | Symptom | Root cause | Fix |
|---|---------|-----------|-----|
| 1 | `ImagePullBackOff` | tag `nginx:1.25.999-broken-tag` does not exist | `kubectl set image deploy/broken-workload api=nginx:1.25-alpine` |
| 2 | `OOMKilled`, exit 137, `CrashLoopBackOff` | memory limit `4Mi` (request defaults to the limit) | raise to `128Mi` limit / `32Mi` request |
| 3 | `Running 0/1` | readiness probe on `/non-existent-health-path` returns 404 | probe `/` |

Faults 2 and 3 fixed in one patch that matches the container by name:

```bash
kubectl patch deploy broken-workload -p '{
  "spec":{"template":{"spec":{"containers":[{
    "name":"api",
    "resources":{"requests":{"memory":"32Mi"},"limits":{"memory":"128Mi"}},
    "readinessProbe":{"httpGet":{"path":"/","port":80}}
  }]}}}}'
kubectl rollout status deploy/broken-workload
```

Note: while a rollout is stuck, the old ReplicaSet's Pods stay around. They disappear once
the new Pods become Ready.

</details>

## What CI verifies

The test applies `broken.yaml`, waits until each fault is actually observed in the Pod
status, prints the triage output, applies the fixes, and asserts 3/3 ready replicas with
the original name, replica count and labels.
