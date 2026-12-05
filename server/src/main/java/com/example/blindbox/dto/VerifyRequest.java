package com.example.blindbox.dto;

import com.fasterxml.jackson.annotation.JsonAlias;
import lombok.Data;

/**
 * 取餐核销请求：{pickup_code}。
 */
@Data
public class VerifyRequest {
    @JsonAlias("pickup_code")
    private String pickupCode;
}
