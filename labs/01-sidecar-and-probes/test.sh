#!/usr/bin/env bash
# Lab 01 end-to-end test
source "$(dirname "$0")/../../scripts/lib.sh"
cd "$(dirname "$0")" || exit 1
NS=lab-01 POD=transactional-processor

step "Apply manifest"
kubectl apply -f manifest.yaml
kubectl wait --for=condition=Ready pod/$POD -n $NS --timeout=120s
endstep

step "Both containers are ready (2/2)"
ready=$(kubectl get pod $POD -n $NS -o jsonpath='{range .status.containerStatuses[*]}{.ready}{" "}{end}')
expect_eq "$ready" "true true " "containers ready"
endstep

step "Sidecar streams the shared log file"
sleep 5
kubectl logs $POD -c log-sidecar -n $NS | tail -5
retry 10 2 bash -c "kubectl logs $POD -c log-sidecar -n $NS | grep -q 'transaction #'" \
  || fail "sidecar shows no transactions"
pass "sidecar output contains transactions"
endstep

step "Delete ready.txt -> readiness fails -> READY 1/2"
kubectl exec $POD -c app-worker -n $NS -- rm /var/log/app/ready.txt
kubectl wait --for=condition=Ready=false pod/$POD -n $NS --timeout=30s
kubectl get pod $POD -n $NS
pass "Pod went NotReady without a restart"
endstep

step "Recreate ready.txt -> READY back to 2/2"
kubectl exec $POD -c app-worker -n $NS -- touch /var/log/app/ready.txt
kubectl wait --for=condition=Ready pod/$POD -n $NS --timeout=30s
kubectl get pod $POD -n $NS
restarts=$(kubectl get pod $POD -n $NS -o jsonpath='{.status.containerStatuses[?(@.name=="app-worker")].restartCount}')
expect_eq "$restarts" "0" "app-worker restart count"
endstep

echo; echo "Lab 01 passed"
