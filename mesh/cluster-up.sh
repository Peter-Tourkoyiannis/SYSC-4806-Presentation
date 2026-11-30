#!/usr/bin/env bash

set -euo pipefail

# Move to the repository root
cd "$(dirname "${BASH_SOURCE[0]}")/.."

# Configuration
CLUSTER_NAME="mini-shopify"
CONTEXT="kind-${CLUSTER_NAME}"
NAMESPACE="mini-shopify"
ISTIO_VERSION="1.32.0"
STOREFRONT_IMAGE="storefront:v1"

# Optional environment variables
DOCKER_BUILDER="${DOCKER_BUILDER:-}"
SKIP_BUILD="${SKIP_BUILD:-false}"
POSTGRES_USER="${POSTGRES_USER:-shopuser}"
POSTGRES_PASSWORD="${POSTGRES_PASSWORD:-shop-demo-password}"

ADDONS_URL="https://raw.githubusercontent.com/istio/istio/${ISTIO_VERSION}/samples/addons"

# Check prerequisites
echo "Checking required tools..."

for tool in docker kind kubectl istioctl curl; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "ERROR: $tool is not installed."
        exit 1
    fi
done

docker info >/dev/null

# Create Kubernetes cluster
echo "Checking Kubernetes cluster..."

if kind get clusters | grep -Fxq "$CLUSTER_NAME"; then
    echo "Cluster already exists."
else
    kind create cluster \
        --name "$CLUSTER_NAME" \
        --config mesh/kind-config.yaml \
        --wait 5m
fi

kubectl config use-context "$CONTEXT"

kubectl wait \
    --for=condition=Ready nodes \
    --all \
    --timeout=300s

# Install Istio
echo "Checking Istio installation..."

if kubectl get deployment istiod -n istio-system >/dev/null 2>&1; then
    echo "Istio is already installed."
else
    istioctl x precheck
    istioctl install --set profile=demo -y
fi

kubectl rollout status deployment/istiod \
    -n istio-system --timeout=300s

kubectl rollout status deployment/istio-ingressgateway \
    -n istio-system --timeout=300s

# Configure ingress NodePort
echo "Configuring ingress gateway..."

kubectl patch svc istio-ingressgateway \
    -n istio-system \
    --type strategic \
    --patch-file mesh/istio/ingress-service-patch.yaml

# Create application namespace
echo "Configuring application namespace..."

kubectl apply -f mesh/k8s/namespace.yaml

# Build storefront image
if [[ "$SKIP_BUILD" == "true" ]]; then
    echo "Skipping Docker build and using existing image."
    docker image inspect "$STOREFRONT_IMAGE" >/dev/null
else
    echo "Building storefront image..."

    if [[ -n "$DOCKER_BUILDER" ]]; then
        docker buildx build \
            --builder "$DOCKER_BUILDER" \
            --load \
            -t "$STOREFRONT_IMAGE" .
    else
        docker build -t "$STOREFRONT_IMAGE" .
    fi
fi

# Load image into Kubernetes
echo "Loading storefront image into kind..."

kind load docker-image "$STOREFRONT_IMAGE" \
    --name "$CLUSTER_NAME"

# Create database credentials
echo "Checking PostgreSQL credentials..."

if kubectl get secret postgres-secret \
    -n "$NAMESPACE" >/dev/null 2>&1; then
    echo "PostgreSQL Secret already exists."
else
    kubectl create secret generic postgres-secret \
        -n "$NAMESPACE" \
        --from-literal=POSTGRES_USER="$POSTGRES_USER" \
        --from-literal=POSTGRES_PASSWORD="$POSTGRES_PASSWORD"
fi

# Deploy PostgreSQL
echo "Deploying PostgreSQL..."

kubectl apply -f mesh/k8s/postgres.yaml

kubectl rollout status deployment/postgres \
    -n "$NAMESPACE" --timeout=300s

# Deploy storefront
echo "Deploying storefront..."

kubectl apply -f mesh/k8s/storefront-v1.yaml

# Reload storefront when a new image has been built
if [[ "$SKIP_BUILD" != "true" ]]; then
    kubectl rollout restart deployment/storefront-v1 \
        -n "$NAMESPACE"
fi

kubectl rollout status deployment/storefront-v1 \
    -n "$NAMESPACE" --timeout=300s

# Configure Istio routing
echo "Configuring Istio routing..."

kubectl apply -f mesh/istio/01-gateway.yaml

# Install observability add-ons
echo "Installing observability add-ons..."

for addon in prometheus grafana jaeger kiali; do
    kubectl apply -f "${ADDONS_URL}/${addon}.yaml"
done

# Wait for observability deployments
for addon in prometheus grafana jaeger kiali; do
    kubectl rollout status "deployment/${addon}" \
        -n istio-system --timeout=300s
done

# Verify infrastructure
echo "Verifying Kubernetes deployments..."

kubectl get pods -n "$NAMESPACE"
kubectl get svc -n "$NAMESPACE"
kubectl get pvc -n "$NAMESPACE"
kubectl get pods -n istio-system

echo "Validating Istio configuration..."

istioctl analyze -n "$NAMESPACE"
istioctl proxy-status

echo "Testing ingress connectivity..."

curl --fail --silent --show-error \
    --retry 10 \
    --retry-delay 2 \
    --retry-connrefused \
    --max-time 10 \
    -H "Host: shop.localhost" \
    http://127.0.0.1/ \
    -o /dev/null

echo ""
echo "========================================"
echo "Mini-Shopify platform is ready!"
echo "========================================"
echo "Storefront: http://shop.localhost"
echo ""
echo "Observability dashboards:"
echo "  istioctl dashboard kiali"
echo "  istioctl dashboard grafana"
echo "  istioctl dashboard prometheus"
echo "  istioctl dashboard jaeger"
echo ""
echo "Jaeger URL: http://localhost:16686/jaeger/"
echo "========================================"
