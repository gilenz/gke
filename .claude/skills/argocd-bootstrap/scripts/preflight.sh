#!/usr/bin/env bash
# Read-only checks before installing Argo CD. Changes nothing.
#   preflight.sh [namespace]
set -uo pipefail

ns=${1:-argocd}
fail=0
ok()   { printf '  ok    %s\n' "$1"; }
warn() { printf '  WARN  %s\n' "$1"; }
bad()  { printf '  FAIL  %s\n' "$1"; fail=1; }

echo "Tooling"
for bin in kubectl helm; do
  if command -v "$bin" >/dev/null 2>&1; then ok "$bin present"; else bad "$bin missing"; fi
done
command -v argocd >/dev/null 2>&1 || warn "argocd CLI missing (needed for cluster add / login)"

echo "Cluster"
ctx=$(kubectl config current-context 2>/dev/null) || ctx=""
if [ -n "$ctx" ]; then
  ok "context: $ctx"
  echo "        >>> confirm this is the intended cluster before continuing <<<"
else
  bad "no current kube-context"
fi

ver=$(kubectl version -o json 2>/dev/null | sed -n 's/.*"minor": *"\([0-9]*\).*/\1/p' | head -1)
if [ -n "$ver" ] && [ "$ver" -ge 27 ] 2>/dev/null; then ok "server 1.$ver"
elif [ -n "$ver" ]; then bad "server 1.$ver, need 1.27+"
else warn "could not determine server version"; fi

if [ "$(kubectl auth can-i '*' '*' --all-namespaces 2>/dev/null)" = "yes" ]; then
  ok "cluster-admin"
else
  bad "not cluster-admin (CRDs and ClusterRoles are required)"
fi

echo "Namespace"
if kubectl get namespace "$ns" >/dev/null 2>&1; then
  warn "namespace $ns already exists"
  kubectl -n "$ns" get deploy 2>/dev/null | grep -q argocd && bad "Argo CD already installed in $ns"
else
  ok "namespace $ns is free"
fi

echo "Ingress"
classes=$(kubectl get ingressclass -o name 2>/dev/null | sed 's|ingressclass.networking.k8s.io/||' | tr '\n' ' ')
[ -n "$classes" ] && ok "ingress classes: $classes" || warn "no IngressClass found"

echo "Existing CRDs"
if kubectl get crd applications.argoproj.io >/dev/null 2>&1; then
  warn "argoproj.io CRDs already present - another Argo CD or Argo Rollouts may share this cluster"
else
  ok "no argoproj.io CRDs yet"
fi

echo
[ "$fail" -eq 0 ] && echo "preflight: PASS" || echo "preflight: FAIL"
exit "$fail"
