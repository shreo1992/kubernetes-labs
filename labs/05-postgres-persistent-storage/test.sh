#!/usr/bin/env bash
# Lab 05 end-to-end test
source "$(dirname "$0")/../../scripts/lib.sh"
cd "$(dirname "$0")" || exit 1
L=app=postgres-server
psql() { kubectl exec deploy/postgres-server -- psql -U postgres -d shop -tAc "$1"; }

step "Apply manifest"
kubectl apply -f manifest.yaml
kubectl rollout status deployment/postgres-server --timeout=240s
retry 30 2 bash -c '[[ $(kubectl get pvc postgres-pvc -o jsonpath="{.status.phase}") == Bound ]]' \
  || fail "PVC not Bound"
kubectl get pvc postgres-pvc
pass "PVC Bound"
endstep

step "Write data"
retry 10 3 psql "SELECT 1" >/dev/null || fail "postgres not accepting connections"
psql "CREATE TABLE customers (id SERIAL PRIMARY KEY, name TEXT NOT NULL, email TEXT);"
psql "INSERT INTO customers (name, email) VALUES ('Ahmed Ali','ahmed@example.com'), ('Sara Hassan','sara@example.com');"
psql "SELECT * FROM customers;"
endstep

step "Kill the Pod and wait for its replacement"
old=$(kubectl get pod -l $L -o jsonpath='{.items[0].metadata.name}')
kubectl delete pod "$old" --wait=true
retry 60 2 bash -c "[[ \$(kubectl get pod -l $L --field-selector=status.phase=Running -o name | wc -l) -eq 1 ]] && ! kubectl get pod $old >/dev/null 2>&1" \
  || fail "replacement Pod did not start"
kubectl wait --for=condition=Ready pod -l $L --timeout=180s
new=$(kubectl get pod -l $L -o jsonpath='{.items[0].metadata.name}')
echo "old Pod: $old  ->  new Pod: $new"
[[ "$old" != "$new" ]] || fail "Pod was not replaced"
endstep

step "Data survived the restart"
count=$(psql "SELECT count(*) FROM customers;")
psql "SELECT * FROM customers;"
expect_eq "$count" "2" "rows in customers after Pod replacement"
kubectl logs -l $L | grep -q "Skipping initialization" && pass "initdb was skipped (existing data directory reused)"
endstep

echo; echo "Lab 05 passed"
