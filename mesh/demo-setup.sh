#!/usr/bin/env bash

set -euo pipefail

NAMESPACE="mini-shopify"
KUBE_CONTEXT="${KUBE_CONTEXT:-kind-mini-shopify}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if ! command -v kubectl >/dev/null 2>&1; then
    echo "ERROR: kubectl is not installed."
    exit 1
fi

if ! kubectl config get-contexts "$KUBE_CONTEXT" -o name | grep -Fxq "$KUBE_CONTEXT"; then
    echo "ERROR: Kubernetes context '$KUBE_CONTEXT' is not configured."
    exit 1
fi

kubectl config use-context "$KUBE_CONTEXT"

if ! kubectl get namespace "$NAMESPACE" >/dev/null 2>&1; then
    echo "ERROR: Namespace '$NAMESPACE' does not exist. Set up the mesh cluster first."
    exit 1
fi

echo "Waiting for storefront and payment-service deployments..."
kubectl rollout status deployment/storefront-v1 \
    -n "$NAMESPACE" --timeout=300s
kubectl rollout status deployment/payment-service \
    -n "$NAMESPACE" --timeout=300s

echo "Verifying workload service accounts..."
kubectl get serviceaccount storefront payment-service -n "$NAMESPACE"

echo "Applying Istio security policies..."
kubectl apply --dry-run=client -f "$SCRIPT_DIR/istio/02-security.yaml"
kubectl apply -f "$SCRIPT_DIR/istio/02-security.yaml"

echo "Verifying workloads and security policies..."
kubectl get pods -n "$NAMESPACE"
kubectl get serviceaccount -n "$NAMESPACE"
kubectl get peerauthentication,authorizationpolicy -n "$NAMESPACE"
