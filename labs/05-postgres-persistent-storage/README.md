# Lab 05 - PostgreSQL on a PersistentVolumeClaim

## Goal

Run PostgreSQL on a PersistentVolumeClaim, write data, kill the Pod, and prove the data
is still there.

## What gets created

| Resource | Name | Details |
|----------|------|---------|
| PersistentVolumeClaim | `postgres-pvc` | `ReadWriteOnce`, `1Gi`, default StorageClass |
| Deployment | `postgres-server` | 1 replica, `Recreate`, `postgres:16-alpine`, port 5432 |
| Volume | `db-data` | backed by `postgres-pvc`, mounted at `/var/lib/postgresql/data` |

Environment: `POSTGRES_PASSWORD`, `POSTGRES_DB=shop`,
`PGDATA=/var/lib/postgresql/data/pgdata`.

## Design decisions

| Decision | Reason |
|----------|--------|
| `strategy: Recreate` | A rolling update could run two postgres processes on one data directory, or hang waiting for the RWO volume to detach |
| `PGDATA` in a subdirectory | Many volumes have `lost+found` at their root and `initdb` refuses a non-empty directory |
| `pg_isready` readiness probe | The Pod is Ready only once postgres accepts connections |

## Walkthrough

```bash
kubectl apply -f manifest.yaml
kubectl get pvc postgres-pvc                     # Bound
kubectl rollout status deployment/postgres-server

kubectl exec -it deploy/postgres-server -- psql -U postgres -d shop -c "
CREATE TABLE customers (id SERIAL PRIMARY KEY, name TEXT NOT NULL, email TEXT);
INSERT INTO customers (name, email) VALUES
  ('Ahmed Ali','ahmed@example.com'), ('Sara Hassan','sara@example.com');"

kubectl delete pod -l app=postgres-server
kubectl get pods -l app=postgres-server -w       # new Pod name, 1/1 Running
kubectl exec -it deploy/postgres-server -- psql -U postgres -d shop -c "SELECT * FROM customers;"
```

## What CI verifies

- The PVC becomes `Bound` (kind's `local-path` provisioner, `WaitForFirstConsumer`)
- Two rows are inserted, the Pod is deleted, a **different** Pod comes up
- The new Pod reads the same 2 rows, and its logs show `initdb` was skipped

## Key takeaways

- The PVC outlives the Pod; deleting the Deployment does not delete the data.
- In production, the password belongs in a Secret and databases usually run as a StatefulSet.
