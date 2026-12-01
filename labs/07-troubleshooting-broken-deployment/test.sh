#!/usr/bin/env bash
# Lab 07 end-to-end test: reproduce the incident, triage, fix three faults
source "$(dirname "$0")/../../scripts/lib.sh"
cd "$(dirname "$0")" || exit 1
D=deployment/broken-workload
L=app=core-api-service

triage() {
  kubectl get pods -l $L -o wide
  local pod
  pod=$(kubectl get pods -l $L --sort-by=.metadata.creationTimestamp -o jsonpath='{.items[-1:].metadata.name}')
  kubectl describe pod "$pod" | sed -n '/Containers:/,/Conditions:/p'
  kubectl get events --field-selector involvedObject.name="$pod" --sort-by=.lastTimestamp | tail -8
}
reasons() {
  kubectl get pods -l $L -o jsonpath='{range .items[*].status.containerStatuses[*]}{.state.waiting.reason}{" "}{.lastState.terminated.reason}{" "}{end}'
}

step "Reproduce the incident"
kubectl apply -f broken.yaml
endstep

step "Fault 1 - ImagePullBackOff"
retry 30 3 bash -c "$(declare -f reasons); L=$L; reasons | grep -Eq 'ImagePullBackOff|ErrImagePull'" \
  || fail "fault 1 not reproduced"
triage
echo "Diagnosis: image tag nginx:1.25.999-broken-tag does not exist"
kubectl set image $D api=nginx:1.25-alpine
endstep

step "Fault 2 - container killed for memory (limit 4Mi)"
retry 40 3 bash -c "$(declare -f reasons); L=$L; reasons | grep -Eq 'OOMKilled|CrashLoopBackOff|RunContainerError|StartError'" \
  || fail "fault 2 not reproduced"
triage
echo "Diagnosis: memory limit 4Mi is far below what nginx needs (OOMKilled, exit 137)"
endstep

step "Fault 3 - readiness probe path (visible once memory is fixed)"
kubectl get $D -o jsonpath='{.spec.template.spec.containers[0].readinessProbe}'; echo
echo "Diagnosis: /non-existent-health-path returns 404, so Pods would stay Running 0/1"
endstep

step "Fix faults 2 and 3 in one patch (name, replicas and labels unchanged)"
kubectl patch $D -p '{
  "spec":{"template":{"spec":{"containers":[{
    "name":"api",
    "resources":{"requests":{"memory":"32Mi"},"limits":{"memory":"128Mi"}},
    "readinessProbe":{"httpGet":{"path":"/","port":80}}
  }]}}}}'
kubectl rollout status $D --timeout=180s
kubectl get $D
kubectl get pods -l $L
endstep

step "Verify"
expect_eq "$(kubectl get $D -o jsonpath='{.status.readyReplicas}')" "3" "ready replicas"
expect_eq "$(kubectl get $D -o jsonpath='{.spec.replicas}')" "3" "spec.replicas unchanged"
expect_eq "$(kubectl get $D -o jsonpath='{.metadata.labels.app}')" "core-api-service" "label unchanged"
endstep

echo; echo "Lab 07 passed"
