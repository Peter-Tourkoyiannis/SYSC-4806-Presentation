# Mini-Shopify — Istio Service Mesh Demo

## 1. Overview

This project demonstrates Istio service mesh capabilities using
the Mini-Shopify Spring Boot application running in a local
Kubernetes cluster.

The platform runs locally using Docker, kind, Kubernetes,
Istio and PostgreSQL. No Azure resources are required.

## 2. Prerequisites

Install the following tools before running the setup script:

- Docker Desktop or Docker Engine
- kind
- kubectl
- istioctl
- Bash (Git Bash on Windows)
- curl

The platform was developed and tested using:

| Tool | Version |
|---|---|
| Docker Engine | 29.9.3 |
| kind | 0.33.0 |
| Kubernetes | 1.37.0 |
| kubectl | 1.36.1 |
| Istio | 1.32.0 |
| Java | 21 |
| PostgreSQL | 17 |

Java and Maven are provided by the Docker build images and
do not need to be installed locally for containerization.

Ensure Docker is running and port 80 is available.

## 3. Project Structure

    Dockerfile
    .dockerignore
    mesh/
    ├── cluster-up.sh
    ├── demo-setup.sh
    ├── kind-config.yaml
    ├── DEMO.md
    ├── k8s/
    │   ├── namespace.yaml
    │   ├── postgres.yaml
    │   └── storefront-v1.yaml
    └── istio/
        ├── 01-gateway.yaml
        ├── 02-security.yaml
        └── ingress-service-patch.yaml

## 4. Automated Setup

Clone the repository and navigate to its root directory.

On Windows, use Git Bash rather than the WSL bash command.

Run the setup script:

    bash mesh/cluster-up.sh

The script performs the following operations:

1. Verifies the required tools.
2. Creates the kind Kubernetes cluster if required.
3. Installs Istio using the demo profile.
4. Configures the ingress gateway NodePort.
5. Creates the application namespace.
6. Builds and loads the storefront Docker image.
7. Creates the local PostgreSQL Secret if required.
8. Deploys PostgreSQL with persistent storage.
9. Deploys the storefront with Istio sidecar injection.
10. Configures the Gateway and VirtualService.
11. Installs the observability add-ons.
12. Validates the infrastructure and ingress connectivity.

Once completed, open:

    http://shop.localhost

### Windows PowerShell

If PowerShell launches WSL instead of Git Bash, explicitly
open Git Bash using:

    & "C:\Program Files\Git\bin\bash.exe"

Then execute the setup script from Git Bash.

### Using an Existing Docker Image

If the storefront image has already been built:

    SKIP_BUILD=true bash mesh/cluster-up.sh

### Using a Custom Docker Builder

If the default Docker builder fails, create an isolated
BuildKit builder:

    docker buildx create --name shopify-builder --driver docker-container
    docker buildx inspect shopify-builder --bootstrap

Run the setup script using the custom builder:

    DOCKER_BUILDER=shopify-builder bash mesh/cluster-up.sh

## 5. Architecture

    Browser (shop.localhost:80)
                |
                v
    kind Port Mapping (80 -> 30080)
                |
                v
    Istio Ingress Gateway
                |
        Gateway / VirtualService
                |
                v
    Storefront Service (8080)
                |
                v
    Storefront Pod
    [Envoy Proxy + Spring Boot]
                |
                v
    PostgreSQL Service (5432)
                |
                v
    PostgreSQL Pod
                |
                v
    Persistent Volume

The Gateway and VirtualService configure the ingress
Envoy proxy to route requests to the storefront.

The storefront uses the existing Spring Boot prod profile
with a local PostgreSQL database.

The application namespace enables automatic Istio sidecar
injection. PostgreSQL is explicitly excluded from sidecar
injection.

## 6. Platform Configuration

| Component | Configuration |
|---|---|
| Cluster | mini-shopify |
| Kubernetes context | kind-mini-shopify |
| Application namespace | mini-shopify |
| Storefront image | storefront:v1 |
| Storefront service | storefront |
| Storefront port | 8080 |
| Storefront service account | storefront |
| Storefront version label | v1 |
| Database service | postgres |
| Database name | minishopify |
| Database port | 5432 |
| Persistent storage | 2 GiB |
| Ingress NodePort | 30080 |
| Host port | 80 |
| Hostname | shop.localhost |

The local database credentials are provided through a
Kubernetes Secret named postgres-secret.

The default credentials in the setup script are intended
only for local demonstration purposes.

Existing database Secrets are preserved when rerunning
the script.

## 7. Platform Verification

### Verify Kubernetes Context

    kubectl config current-context

Expected:

    kind-mini-shopify

### Verify Application Pods

    kubectl get pods -n mini-shopify

Expected:

    postgres-xxxxx        1/1   Running
    storefront-v1-xxxxx   2/2   Running

The storefront contains the Spring Boot application and
the automatically injected Istio Envoy sidecar.

PostgreSQL runs without an Envoy sidecar.

### Verify Services and Persistent Storage

    kubectl get svc -n mini-shopify
    kubectl get pvc -n mini-shopify

The PostgreSQL persistent volume claim should be Bound.

### Verify Database Connectivity

    kubectl logs deployment/storefront-v1 -n mini-shopify -c storefront

The application logs should indicate successful PostgreSQL
connectivity and Spring Boot startup.

### Verify Database Tables

    kubectl exec deployment/postgres -n mini-shopify -- psql -U shopuser -d minishopify -c "\dt"

### Validate Istio Configuration

    istioctl analyze -n mini-shopify

Expected:

    No validation issues found when analyzing namespace: mini-shopify.

### Verify Istio Proxies

    istioctl proxy-status

The ingress gateway, egress gateway and storefront proxy
should appear in the output.

## 8. Ingress Gateway Demonstration

### Demonstrate External Application Access

Open:

    http://shop.localhost

The application is accessible without Kubernetes port
forwarding.

### Verify Gateway Resources

    kubectl get gateway -n mini-shopify
    kubectl get virtualservice -n mini-shopify
    kubectl get svc istio-ingressgateway -n istio-system

### Verify Envoy Routing Rules

    istioctl proxy-config routes deployment/istio-ingressgateway -n istio-system

The routing configuration should contain shop.localhost
and the storefront VirtualService.

### Verify Envoy Destination Clusters

    istioctl proxy-config clusters deployment/istio-ingressgateway -n istio-system

The destination configuration should contain:

    storefront.mini-shopify.svc.cluster.local

### Verify Storefront Sidecar Configuration

    istioctl proxy-config clusters deployment/storefront-v1 -n mini-shopify

The output should include the PostgreSQL service:

    postgres.mini-shopify.svc.cluster.local

### Verify HTTP Response

Windows PowerShell:

    curl.exe -I -H "Host: shop.localhost" http://127.0.0.1/

Git Bash or Linux:

    curl -I -H "Host: shop.localhost" http://127.0.0.1/

Expected response:

    HTTP/1.1 200 OK
    server: istio-envoy

The response demonstrates successful routing through
the Istio ingress gateway.

## 9. Observability

The setup script installs the following Istio sample
observability add-ons:

| Tool | Purpose |
|---|---|
| Prometheus | Metrics collection |
| Grafana | Metrics dashboards |
| Kiali | Service mesh visualization |
| Jaeger | Distributed tracing |

Verify their deployments:

    kubectl get pods -n istio-system

Open the dashboards individually:

    istioctl dashboard kiali
    istioctl dashboard grafana
    istioctl dashboard prometheus
    istioctl dashboard jaeger

Dashboard URLs:

- Kiali: http://localhost:20001
- Grafana: http://localhost:3000
- Prometheus: http://localhost:9090
- Jaeger: http://localhost:16686/jaeger/

Jaeger requires the /jaeger/ path. The root URL opened
automatically by istioctl may return HTTP 404.

Keep the corresponding dashboard command running while
using the dashboard.

Installing the observability tools does not automatically
configure all application metrics or distributed tracing.

## 10. Team Integration

The platform provides the foundation for additional Istio
features, including:

- Canary deployments and traffic splitting.
- Session affinity.
- Mutual TLS and authorization policies.
- Fault injection.
- Retries and timeouts.
- Circuit breaking.
- Distributed tracing and metrics.

The storefront deployment uses app and version labels
to support additional application versions.

The storefront Service selects app: storefront, allowing
multiple versions to share a common service endpoint.

The storefront ServiceAccount provides a distinct service
identity for Istio authorization policies.

PostgreSQL is shared between storefront versions.

## 11. Zero-Trust Payment Demonstration

Run this segment after the cluster and Mehedi's `payment-service`
deployment are available in the `mini-shopify` namespace. The
payment deployment must use the `app: payment-service` label and
the `payment-service` ServiceAccount. The storefront must use the
`storefront` ServiceAccount.

Apply the policies and verify the target workloads:

    bash mesh/demo-setup.sh

To use a different Kubernetes context:

    KUBE_CONTEXT=docker-desktop bash mesh/demo-setup.sh

The script selects the requested context, waits for both deployments,
checks the service accounts, applies `mesh/istio/02-security.yaml`,
and lists the resulting pods and Istio security resources.

### Verify Strict mTLS and Authorization Policy

    kubectl get pods -n mini-shopify
    kubectl get serviceaccount storefront payment-service -n mini-shopify
    kubectl get peerauthentication,authorizationpolicy -n mini-shopify
    kubectl apply --dry-run=client -f mesh/istio/02-security.yaml

The namespace-level `PeerAuthentication` requires mTLS for
sidecar-injected workloads. The payment `AuthorizationPolicy`
allows only the Istio principal
`cluster.local/ns/mini-shopify/sa/storefront`.

### Exercise the Policy

Use the storefront's normal checkout flow and confirm its call to
the payment service succeeds. The exact payment URL, HTTP method,
and request body depend on the deployed payment-service version.

From a sidecar-injected test pod that uses the `default` ServiceAccount,
call the payment service's configured endpoint. Istio should return
HTTP `403`. For example, replace the URL below with the payment
service's actual endpoint:

    kubectl run unauthorized-payment-test -n mini-shopify --rm -i --restart=Never --image=curlimages/curl --overrides='{"apiVersion":"v1","spec":{"serviceAccountName":"default"}}' --command -- curl -i http://payment-service:8080/

Run the same request using the permitted `storefront` ServiceAccount;
it should reach the payment application (the application may return
its own non-403 response for `/`):

    kubectl run storefront-payment-test -n mini-shopify --rm -i --restart=Never --image=curlimages/curl --overrides='{"apiVersion":"v1","spec":{"serviceAccountName":"storefront"}}' --command -- curl -i http://payment-service:8080/

To verify strict mTLS, make a plain-HTTP request from a pod with
sidecar injection disabled; the connection must fail rather than
reach the payment application:

    kubectl run plaintext-payment-test -n mini-shopify --rm -i --restart=Never --image=curlimages/curl --overrides='{"apiVersion":"v1","metadata":{"annotations":{"sidecar.istio.io/inject":"false"}},"spec":{"serviceAccountName":"storefront"}}' --command -- curl -i --max-time 5 http://payment-service:8080/

A failure at the transport layer is expected for this test and is
distinct from the policy's HTTP `403`.

> These policy checks require the payment deployment to have an
> Istio sidecar and the labels/service account listed above. Update
> the example URL if the payment service exposes a different port or
> path.

## 12. Troubleshooting

### Inspect Application Logs

    kubectl logs deployment/storefront-v1 -n mini-shopify -c storefront

### Inspect Database Logs

    kubectl logs deployment/postgres -n mini-shopify

### Inspect Pod Events

    kubectl describe pod -n mini-shopify -l app=storefront

### Verify Local Docker Image

    docker images storefront

### Verify Image Availability Inside kind

    docker exec mini-shopify-control-plane crictl images

### Revalidate Istio

    istioctl analyze -n mini-shopify
    istioctl proxy-status

### Rebuild the Storefront

    bash mesh/cluster-up.sh

On systems requiring the custom builder:

    DOCKER_BUILDER=shopify-builder bash mesh/cluster-up.sh

### Temporary Direct Application Access

If ingress troubleshooting is required, the storefront
can be accessed using temporary port forwarding:

    kubectl port-forward -n mini-shopify svc/storefront 8080:8080

Open http://localhost:8080.

This bypasses the ingress gateway and is intended only
for troubleshooting.

## 13. Cluster Cleanup

WARNING: Deleting the kind cluster removes its Kubernetes
resources, Secrets and locally stored PostgreSQL data.

Only perform cleanup when the environment and its data
are no longer required:

    kind delete cluster --name mini-shopify

The cluster can be recreated using the setup script.

## 14. Validation Status

The following components have been successfully tested:

- Docker image compilation and packaging.
- Local PostgreSQL deployment.
- Persistent volume provisioning.
- Storefront database connectivity.
- Automatic Istio sidecar injection.
- Ingress Gateway and VirtualService routing.
- Browser access through shop.localhost.
- Observability dashboard availability.
- Istio configuration validation.
- Automation script execution against an existing cluster.

A complete fresh-cluster execution of the automation
script remains to be verified.

## 15. Canary and Sticky Sessions

### Part A: The problem, then the sticky-session fix

    kubectl scale deployment/storefront-v1 -n mini-shopify --replicas=2

In the browser, add a product to the cart, then refresh /cart a few times. 
The pod name in the badge changes, and the cart count drops to 0 and comes back, 
because each pod has its own HTTP session.

    kubectl apply -f mesh/istio/03-sticky.yaml

Refresh again: same pod every time, and the cart stays. 
Show the shop-affinity cookie in DevTools.

### Part B: Canary

    kubectl apply -f mesh/k8s/storefront-v2.yaml
    kubectl rollout status deployment/storefront-v2 -n mini-shopify
    kubectl apply -f mesh/istio/04-canary.yaml

    # 50 fresh requests (no cookie) → about 45 v1 / 5 v2
    for i in $(seq 1 50); do curl -s -H "Host: shop.localhost" http://127.0.0.1/ | grep -o 'data-version="v[12]"'; done | sort | uniq -c

    # beta header → always v2
    for i in $(seq 1 10); do curl -s -H "Host: shop.localhost" -H "x-beta: true" http://127.0.0.1/ | grep -o 'data-version="v[12]"'; done | sort | uniq -c

In the browser, use a header extension such as ModHeader to set x-beta: true and show the blue v2 cards. 
Then change the weights to 50/50 and later 0/100 in the YAML on camera, kubectl apply again, and rerun the loop. 
You can also open Kiali (istioctl dashboard kiali) to show the split live.

### To reset between takes:

    kubectl delete -f mesh/k8s/storefront-v2.yaml
    kubectl delete destinationrule storefront -n mini-shopify
    kubectl apply -f mesh/istio/01-gateway.yaml
    kubectl scale deployment/storefront-v1 -n mini-shopify --replicas=1