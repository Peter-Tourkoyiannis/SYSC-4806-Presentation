package com.SYSC4806.MiniShopifyApp.controller;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.bind.annotation.ControllerAdvice;
import org.springframework.web.bind.annotation.ModelAttribute;

@ControllerAdvice
public class AppVersionAdvice {
    @Value("${app.version:v1}")
    private String appVersion;

    // Kubernetes sets HOSTNAME to the pod name
    @Value("${HOSTNAME:local}")
    private String podName;

    @ModelAttribute("appVersion")
    public String appVersion() {
        return appVersion;
    }

    @ModelAttribute("podName")
    public String podName() {
        return podName;
    }
}
