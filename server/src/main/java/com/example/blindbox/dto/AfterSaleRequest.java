package com.example.blindbox.dto;

import lombok.Data;

/**
 * 申请售后请求：{reason, description}
 */
@Data
public class AfterSaleRequest {
    private String reason;
    private String description;
}
