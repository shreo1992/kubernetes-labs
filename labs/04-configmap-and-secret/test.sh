#!/usr/bin/env bash
# Lab 04 end-to-end test
source "$(dirname "$0")/../../scripts/lib.sh"
cd "$(dirname "$0")" || exit 1
POD=config-demo-pod

step "Apply manifest"
kubectl apply -f manifest.yaml
kubectl wait --for=condition=Ready pod/$POD --timeout=120s
endstep

step "Values injected as env vars and printed in logs"
logs=$(kubectl logs $POD)
echo "$logs"
grep -qx 'APP_ENV=staging' <<<"$logs" || fail "APP_ENV missing"
grep -qx 'API_KEY=prod-secret-token-xyz-98214' <<<"$logs" || fail "API_KEY missing"
grep -qx 'log.level=DEBUG' <<<"$logs" || fail "gateway.properties missing"
pass "env vars and mounted file present"
endstep

step "ConfigMap volume is built from ..data symlinks"
kubectl exec $POD -- ls -la /etc/config
kubectl exec $POD -- test -L /etc/config/..data || fail "..data symlink missing"
kubectl exec $POD -- test -L /etc/config/gateway.properties || fail "gateway.properties is not a symlink"
pass "atomic-swap symlink layout"
endstep

step "Update the ConfigMap -> mounted file changes without a restart"
kubectl patch configmap payment-config --type merge -p \
  '{"data":{"APP_ENV":"production","gateway.properties":"timeout.connect=3000\ntimeout.read=10000\nlog.level=INFO\n"}}'
retry 40 3 bash -c "kubectl exec $POD -- grep -qx 'log.level=INFO' /etc/config/gateway.properties" \
  || fail "mounted file was not updated"
kubectl exec $POD -- cat /etc/config/gateway.properties
pass "mounted file updated live"
expect_eq "$(kubectl exec $POD -- cat /etc/config/APP_ENV)" "production" "APP_ENV file (volume)"
expect_eq "$(kubectl exec $POD -- printenv APP_ENV)" "staging" "APP_ENV env var (unchanged until restart)"
expect_eq "$(kubectl get pod $POD -o jsonpath='{.status.containerStatuses[0].restartCount}')" "0" "restart count"
endstep

echo; echo "Lab 04 passed"
