#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
if [[ "$(kubectl config current-context)" != "kind-mini-shopify" ]]; then
    echo "ERROR: Current kubectl context is not kind-mini-shopify. Run bash mesh/cluster-up.sh first."
    exit 1
fi
echo "Building payment-service..."
docker build -t payment-service:v1 payment-service
kind load docker-image payment-service:v1 --name mini-shopify
kubectl apply -f mesh/k8s/payment-service.yaml
kubectl rollout status deployment/payment-service -n mini-shopify --timeout=180s

echo "Building modified storefront..."
docker build -t storefront:v1 .
kind load docker-image storefront:v1 --name mini-shopify
kubectl apply -f mesh/k8s/storefront-v1.yaml
kubectl rollout restart deployment/storefront-v1 -n mini-shopify
kubectl rollout status deployment/storefront-v1 -n mini-shopify --timeout=180s

echo "Current pods:"
kubectl get pods -n mini-shopify
printf '\nDemo storefront: http://shop.localhost\nStart dashboards separately: istioctl dashboard kiali ; istioctl dashboard jaeger\n'
