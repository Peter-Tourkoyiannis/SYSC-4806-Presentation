# Istio Resilience Demo

## Overview

This demo demonstrates fault injection, automatic retries and request timeouts using Istio on the Mini-Shopify payment service.

## Prerequisites

Run from the repository root:

```bash
bash mesh/cluster-up.sh
bash mesh/payment-up.sh
```

## 1. Fault Injection

```bash
kubectl set env deployment/payment-service -n mini-shopify PAYMENT_FAILURE_PERCENT=0 PAYMENT_DELAY_MS=0
kubectl rollout status deployment/payment-service -n mini-shopify
kubectl apply -f mesh/istio/04-fault-injection.yaml
```

Istio injects HTTP 503 errors into approximately 50% of payment requests. Failed checkouts display a friendly error and preserve the cart.

```bash
kubectl delete -f mesh/istio/04-fault-injection.yaml
```

## 2. Automatic Retries

Configure the payment service to fail randomly:

```bash
kubectl set env deployment/payment-service -n mini-shopify PAYMENT_FAILURE_PERCENT=50 PAYMENT_DELAY_MS=0
kubectl rollout status deployment/payment-service -n mini-shopify
kubectl apply -f mesh/istio/04-no-retries.yaml
```

Attempt several checkouts and observe the failures. Then enable automatic retries:

```bash
kubectl apply -f mesh/istio/04-retries.yaml
```

Istio performs up to three additional attempts on HTTP 503 responses. The theoretical success rate increases from 50% to 93.75%, assuming independent failures.

In manual testing, 14 out of 15 checkout attempts succeeded with retries enabled.

Retries are safe in this demo because the payment service is stateless and does not process real charges. Production payment systems require idempotency.

## 3. Timeouts

```bash
kubectl set env deployment/payment-service -n mini-shopify PAYMENT_FAILURE_PERCENT=0 PAYMENT_DELAY_MS=5000
kubectl rollout status deployment/payment-service -n mini-shopify
kubectl apply -f mesh/istio/04-no-retries.yaml
```

The payment service now takes five seconds to respond.

```bash
kubectl apply -f mesh/istio/04-timeout.yaml
```

Istio stops waiting after two seconds. Checkout displays a payment unavailable message and preserves the cart.

## 4. Cleanup

```bash
kubectl set env deployment/payment-service -n mini-shopify PAYMENT_FAILURE_PERCENT=0 PAYMENT_DELAY_MS=0
kubectl rollout status deployment/payment-service -n mini-shopify
kubectl delete virtualservice payment-resilience -n mini-shopify --ignore-not-found
```

## Limitations

The resilience VirtualService files represent separate demo scenarios and must be applied individually because they share the same resource name. Fault injection is demonstrated separately from retries and timeouts. Circuit breaking is outside the scope of this implementation.