# Lab 06 - Multi-Tenant Namespace: Quotas and Least-Privilege RBAC

## Goal

Give a team its own namespace with resource guardrails and a least-privilege identity,
then prove the permissions with `kubectl auth can-i`.

## What gets created (namespace `tenant-finance`)

| Resource | Name | Purpose |
|----------|------|---------|
| LimitRange | `container-limits` | default limits `200m`/`256Mi`, default requests `50m`/`64Mi` |
| ResourceQuota | `finance-quota` | `requests.cpu 500m`, `requests.memory 1Gi`, `limits.cpu 1000m`, `limits.memory 2Gi`, `pods 3` |
| ServiceAccount | `finance-developer` | the team identity |
| Role | `pod-manager` | get/list/watch/create/delete on pods & services, get on `pods/log` - nothing else |
| RoleBinding | `bind-finance-developer` | grants `pod-manager` to `finance-developer` |

## Why LimitRange and ResourceQuota go together

A quota on requests/limits makes the API server reject any Pod that does not declare them.
The LimitRange fills in defaults at admission, so plain `kubectl run` still works.

## Walkthrough

```bash
kubectl apply -f manifest.yaml
SA=system:serviceaccount:tenant-finance:finance-developer

kubectl auth can-i list   pods    -n tenant-finance --as=$SA   # yes
kubectl auth can-i delete pods    -n tenant-finance --as=$SA   # yes
kubectl auth can-i get    secrets -n tenant-finance --as=$SA   # no
kubectl auth can-i list   pods    -n default        --as=$SA   # no

kubectl auth can-i --list -n tenant-finance --as=$SA
```

## What CI verifies

| Check | Expected |
|-------|----------|
| list / delete pods in `tenant-finance` | yes |
| get `pods/log` in `tenant-finance` | yes |
| get secrets in `tenant-finance` | no |
| list pods in `default` | no |
| create deployments in `tenant-finance` | no |

Plus: a Pod created without resources receives the LimitRange defaults, and the 4th Pod is
rejected with `exceeded quota: finance-quota`.

## Key takeaways

- RBAC is additive: there is no deny rule; anything not granted is denied.
- `pods/log` is a subresource and must be granted explicitly.
- `roleRef` is immutable - recreate the RoleBinding to change it.
