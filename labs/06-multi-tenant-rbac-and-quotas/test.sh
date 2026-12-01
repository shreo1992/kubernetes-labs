#!/usr/bin/env bash
# Lab 06 end-to-end test
source "$(dirname "$0")/../../scripts/lib.sh"
cd "$(dirname "$0")" || exit 1
NS=tenant-finance
SA=system:serviceaccount:tenant-finance:finance-developer
can() { kubectl auth can-i "$@" --as=$SA || true; }

step "Apply manifest"
kubectl apply -f manifest.yaml
kubectl get limitrange,resourcequota,serviceaccount,role,rolebinding -n $NS
endstep

step "RBAC checks with kubectl auth can-i"
expect_eq "$(can list pods -n $NS)"     "yes" "list pods in $NS"
expect_eq "$(can delete pods -n $NS)"   "yes" "delete pods in $NS"
expect_eq "$(can get pods/log -n $NS)"  "yes" "read pod logs in $NS"
expect_eq "$(can get secrets -n $NS)"   "no"  "get secrets in $NS"
expect_eq "$(can list pods -n default)" "no"  "list pods in default"
expect_eq "$(can create deployments -n $NS)" "no" "create deployments in $NS"
endstep

step "LimitRange injects defaults into a Pod without resources"
kubectl run q1 -n $NS --image=busybox:1.36 -- sleep 3600
res=$(kubectl get pod q1 -n $NS -o jsonpath='{.spec.containers[0].resources}')
echo "$res"
echo "$res" | grep -q '"cpu":"200m"' || fail "default CPU limit not injected"
echo "$res" | grep -q '"cpu":"50m"'  || fail "default CPU request not injected"
pass "defaults injected"
endstep

step "ResourceQuota caps the namespace at 3 Pods"
kubectl run q2 -n $NS --image=busybox:1.36 -- sleep 3600
kubectl run q3 -n $NS --image=busybox:1.36 -- sleep 3600
if out=$(kubectl run q4 -n $NS --image=busybox:1.36 -- sleep 3600 2>&1); then
  fail "4th Pod was admitted"
fi
echo "$out"
echo "$out" | grep -q "exceeded quota: finance-quota" || fail "unexpected rejection reason"
pass "4th Pod rejected by quota"
kubectl describe resourcequota finance-quota -n $NS
endstep

echo; echo "Lab 06 passed"
