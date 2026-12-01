#!/usr/bin/env bash
# Lab 03 end-to-end test (installs ingress-nginx into the kind cluster)
source "$(dirname "$0")/../../scripts/lib.sh"
cd "$(dirname "$0")" || exit 1
EXPECTED="Hello from Order Backend Service!"

step "Install ingress-nginx and make it the default IngressClass"
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.11.3/deploy/static/provider/kind/deploy.yaml
kubectl rollout status deployment/ingress-nginx-controller -n ingress-nginx --timeout=240s
kubectl annotate ingressclass nginx ingressclass.kubernetes.io/is-default-class=true --overwrite
endstep

step "Apply manifest"
# The admission webhook may need a few seconds after the controller is Ready
retry 10 5 kubectl apply -f manifest.yaml || fail "apply failed"
kubectl rollout status deployment/order-backend --timeout=120s
endstep

step "Service has 2 endpoints"
retry 10 2 bash -c '[[ $(kubectl get endpoints order-service -o jsonpath="{.subsets[0].addresses[*].ip}" | wc -w) -eq 2 ]]' \
  || fail "expected 2 endpoints"
kubectl get endpoints order-service
pass "2 endpoints"
endstep

step "In-cluster DNS: short name and FQDN"
out=$(incluster_curl http://order-service)
expect_eq "$out" "$EXPECTED" "curl http://order-service"
out=$(incluster_curl http://order-service.default.svc.cluster.local)
expect_eq "$out" "$EXPECTED" "curl FQDN"
endstep

step "Ingress routes api.localdev.me/orders from outside the cluster"
kubectl get ingress api-gateway-ingress
kubectl describe ingress api-gateway-ingress
retry 20 3 bash -c "curl -s --max-time 5 -H 'Host: api.localdev.me' http://localhost/orders | grep -qx '$EXPECTED'" \
  || fail "ingress did not route /orders"
pass "Ingress: GET http://api.localdev.me/orders -> $EXPECTED"
code=$(curl -s -o /dev/null -w '%{http_code}' -H 'Host: api.localdev.me' http://localhost/other)
expect_eq "$code" "404" "paths outside /orders are not routed"
endstep

echo; echo "Lab 03 passed"
