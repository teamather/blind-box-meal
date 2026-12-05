package com.example.blindbox.dto;

import lombok.Data;

import java.math.BigDecimal;

/**
 * 管理员处理售后请求：{approve, refundAmount, note}
 */
@Data
public class AfterSaleHandleRequest {
    /** true 同意退款 / false 拒绝 */
    private Boolean approve;
    /** 同意时必填：退款金额（部分/全额），不得大于订单实付 */
    private BigDecimal refundAmount;
    private String note;
}
