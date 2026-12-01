#!/usr/bin/env bash
# Lab 02 end-to-end test
source "$(dirname "$0")/../../scripts/lib.sh"
cd "$(dirname "$0")" || exit 1
D=deployment/web-store
image() { kubectl get $D -o jsonpath='{.spec.template.spec.containers[0].image}'; }
ready() { kubectl get $D -o jsonpath='{.status.readyReplicas}'; }

step "v1: deploy nginx:1.24-alpine"
kubectl apply -f manifest.yaml
kubectl rollout status $D --timeout=180s
expect_eq "$(ready)" "4" "ready replicas"
endstep

step "v2: rolling update to nginx:1.25-alpine"
kubectl set image $D nginx=nginx:1.25-alpine
kubectl annotate $D kubernetes.io/change-cause="v2: nginx:1.25-alpine" --overwrite
kubectl rollout status $D --timeout=180s
expect_eq "$(image)" "nginx:1.25-alpine" "image"
expect_eq "$(ready)" "4" "ready replicas"
endstep

step "v3: broken release stalls while 4 healthy Pods keep serving"
kubectl set image $D nginx=nginx:non-existent-tag-broken
kubectl annotate $D kubernetes.io/change-cause="v3: broken tag" --overwrite
if kubectl rollout status $D --timeout=45s; then fail "broken rollout unexpectedly succeeded"; fi
kubectl get pods -l app=web-store
retry 15 2 bash -c "kubectl get pods -l app=web-store -o jsonpath='{.items[*].status.containerStatuses[*].state.waiting.reason}' | grep -Eq 'ImagePullBackOff|ErrImagePull'" \
  || fail "no ImagePullBackOff Pod found"
pass "new Pod is stuck pulling the image"
expect_eq "$(ready)" "4" "ready replicas during broken rollout (maxUnavailable: 0)"
endstep

step "History and rollback"
kubectl rollout history $D
kubectl rollout undo $D
kubectl rollout status $D --timeout=180s
expect_eq "$(image)" "nginx:1.25-alpine" "image after rollback"
expect_eq "$(ready)" "4" "ready replicas after rollback"
kubectl rollout history $D
endstep

echo; echo "Lab 02 passed"
