# Mini-Shopify simulated payment + observability demo

The application remains the original Milestone 2 storefront, with one **demo-only** HTTP call to `payment-service` after stock validation and before order/inventory persistence.
No real payments are processed. The payment response is stateless and cannot make irreversible charges.

## 1. Requirements

Peter's PR #1 already merged and cluster installed. Run these commands from the repository root. The quickest route is `bash mesh/payment-up.sh` after the initial cluster is running.
Ensure Docker, kind, kubectl and istioctl are installed. Windows: use Git Bash for Bash commands.

### Build and deploy payment service

```bash
docker build -t payment-service:v1 payment-service
kind load docker-image payment-service:v1 --name mini-shopify
kubectl apply -f mesh/k8s/payment-service.yaml
kubectl rollout status deployment/payment-service -n mini-shopify --timeout=180s
kubectl get pods -n mini-shopify
```

Expected `payment-service-xxxxx` should show `2/2` ready (Java app + Envoy sidecar).

### Rebuild and deploy storefront

```bash
docker build -t storefront:v1 .
kind load docker-image storefront:v1 --name mini-shopify
kubectl apply -f mesh/k8s/storefront-v1.yaml
kubectl rollout restart deployment/storefront-v1 -n mini-shopify
kubectl rollout status deployment/storefront-v1 -n mini-shopify --timeout=180s
```

Open http://shop.localhost . Create/browse a shop, add 1–2 products to cart and place the order. The storefront calls `http://payment-service:8081/pay` before saving the order and reducing stock. The cart still clears only on successful checkout.

## 2. Verify the service without needing a browser checkout

```bash
kubectl port-forward -n mini-shopify svc/payment-service 8081:8081
```

In another terminal:

```bash
curl -s -X POST http://localhost:8081/pay -H 'Content-Type: application/json' -d '{"attemptId":"demo-1","amount":60.00,"currency":"CAD"}'
```

Response is expected to contain `"status":"APPROVED"`, the echoed `"attemptId"`, and a simulation-only transaction ID.

## 3. Kiali / Jaeger

In separate terminals:

```bash
istioctl dashboard kiali
istioctl dashboard jaeger
```

Generate real requests by placing an order at http://shop.localhost .

- **Kiali:** select the `mini-shopify` namespace, change graph time window if required, and look for traffic from `storefront` to `payment-service`.
- **Jaeger:** search services `MiniShopifyApp` (Spring app name) and `payment-service`. The trace should include a storefront HTTP server span, outgoing POST `/pay`, payment HTTP server span, and an optional `payment.simulate` span.
- The Spring Boot auto-configured `RestClient.Builder` carries the HTTP trace context. Both services export traces to Jaeger using OTLP HTTP/4318.
- The above produces **application spans**. Additional Envoy proxy spans require separate Istio Telemetry/extension-provider configuration; do not claim Envoy tracing is already enabled.

## 4. Fault behavior

If the payment service is down or responds with an error, checkout shows an error and leaves the cart unchanged. The order is not saved and inventory remains untouched because the call happens before database mutation.

**Important limits:** This is not a production payment integration. A real external payment charge cannot participate in a database transaction and needs idempotency, payment state, compensation or a saga. The demo uses only a stateless approval response.

## 5. Recording script (about 90 seconds)

"Our existing Mini-Shopify checkout originally ran entirely inside Spring Boot. For this demo, I separated simulated payment approval into a small HTTP service. After validating the cart and stock, CheckoutService sends the order total to payment-service before saving the order. Since it is just a simulation, no money moves. Both services run in the mesh with Envoy sidecars. In Kiali we can see traffic between storefront and payment-service. Using Micrometer Tracing and OTLP, we can find a checkout request in Jaeger and follow its spans across the HTTP service boundary. The RestClient uses Spring Boot's instrumented builder to propagate tracing context. If the payment service fails, checkout does not save the order or reduce inventory, and the user's cart stays available."

Only claim points you can actually display on screen.
