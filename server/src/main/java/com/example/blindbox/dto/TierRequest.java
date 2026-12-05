package com.example.blindbox.dto;

import lombok.Data;

import java.math.BigDecimal;

@Data
public class TierRequest {
    private String title;
    private BigDecimal price;
    private Integer dishCount;
    private String description;
    private Integer enabled;
}
