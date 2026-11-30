package com.SYSC4806.paymentservice;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

import java.math.BigDecimal;

import io.micrometer.observation.ObservationRegistry;
import org.junit.jupiter.api.Test;
import org.springframework.web.server.ResponseStatusException;

class PaymentControllerTest {
    private final PaymentController controller = new PaymentController(ObservationRegistry.create());

    @Test
    void approvesPositiveCanadianDollarAmount() {
        var result = controller.pay(new PaymentController.PaymentRequest("attempt-1", new BigDecimal("60.00"), "CAD"));
        assertEquals("APPROVED", result.status());
    }

    @Test
    void rejectsInvalidAmount() {
        assertThrows(ResponseStatusException.class, () -> controller.pay(
            new PaymentController.PaymentRequest("attempt-2", BigDecimal.ZERO, "CAD")));
    }
}
