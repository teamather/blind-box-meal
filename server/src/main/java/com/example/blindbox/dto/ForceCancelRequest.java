package com.example.blindbox.dto;

import lombok.Data;

/**
 * 管理员强制取消请求：{liability, reason}
 * liability: customer(顾客责任) / merchant(商家责任) / system(系统责任)
 */
@Data
public class ForceCancelRequest {
    /** customer / merchant / system */
    private String liability;
    private String reason;
}
