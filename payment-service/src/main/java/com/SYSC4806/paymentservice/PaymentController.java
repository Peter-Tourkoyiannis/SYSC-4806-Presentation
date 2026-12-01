package com.SYSC4806.paymentservice;

import java.math.BigDecimal;
import java.util.UUID;

import io.micrometer.observation.Observation;
import io.micrometer.observation.ObservationRegistry;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.beans.factory.annotation.Value;
import java.util.concurrent.ThreadLocalRandom;

@RestController
public class PaymentController {
    private final ObservationRegistry observations;

    @Value("${payment.failure-percent:0}")
    private int failurePercent;

    @Value("${payment.delay-ms:0}")
    private long delayMs;

    public PaymentController(ObservationRegistry observations) {
        this.observations = observations;
    }

    @GetMapping("/health")
    public String health() {
        return "ok";
    }

    @PostMapping("/pay")
    public PaymentResponse pay(@RequestBody PaymentRequest request) {
        if (request == null || request.amount() == null
                || request.amount().compareTo(BigDecimal.ZERO) <= 0
                || !"CAD".equals(request.currency())
                || request.attemptId() == null || request.attemptId().isBlank()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Invalid simulated payment request");
        }


        // Simulate a slow payment service.
        if (delayMs > 0) {
            try {
                Thread.sleep(delayMs);
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                throw new ResponseStatusException(
                        HttpStatus.SERVICE_UNAVAILABLE);
            }
        }

        // Simulate intermittent payment failures.
        if (ThreadLocalRandom.current().nextInt(100) < failurePercent) {
            throw new ResponseStatusException(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "Simulated payment failure");
        }



        // No external payment provider, money transfer or persistent state.
        return Observation.createNotStarted("payment.simulate", observations)
            .observe(() -> new PaymentResponse("APPROVED", UUID.randomUUID().toString(), request.attemptId()));
    }

    public record PaymentRequest(String attemptId, BigDecimal amount, String currency) { }
    public record PaymentResponse(String status, String transactionId, String attemptId) { }
}
