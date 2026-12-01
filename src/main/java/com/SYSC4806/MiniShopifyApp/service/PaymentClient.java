package com.SYSC4806.MiniShopifyApp.service;

import java.math.BigDecimal;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;

/** HTTP client for a demo-only, stateless payment service. */
@Component
public class PaymentClient {

    private final RestClient client;
    private final boolean enabled;

    public PaymentClient(RestClient.Builder builder,
                         @Value("${payment.service.url:http://localhost:8081}") String url,
                         @Value("${payment.service.enabled:false}") boolean enabled) {
        // Use Spring Boot's auto-configured builder to propagate trace context.
        this.client = builder.baseUrl(url).build();
        this.enabled = enabled;
    }

    public void authorize(double total) {
        if (!enabled) {
            return; // Original local/Milestone 2 flow remains unchanged.
        }
        try {
            String attemptId = java.util.UUID.randomUUID().toString();
            PaymentResponse response = client.post()
                .uri("/pay")
                .body(new PaymentRequest(attemptId, BigDecimal.valueOf(total), "CAD"))
                .retrieve()
                .body(PaymentResponse.class);
            if (response == null || !"APPROVED".equals(response.status())
                    || !attemptId.equals(response.attemptId())) {
                throw new IllegalArgumentException("Simulated payment was declined. Cart is unchanged.");
            }
        } catch (RestClientException ex) {
            // CheckoutController already displays IllegalArgumentException and preserves the cart.
            throw new IllegalArgumentException("Payment service unavailable. Please try again.", ex);
        }
    }

    public record PaymentRequest(String attemptId, BigDecimal amount, String currency) { }
    public record PaymentResponse(String status, String transactionId, String attemptId) { }
}
