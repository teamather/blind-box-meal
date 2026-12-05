package com.example.blindbox.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Data
@TableName("after_sale")
public class AfterSale {
    @TableId(type = IdType.AUTO)
    private Long id;
    private Long orderId;
    private Long userId;
    private Long shopId;
    private String reason;
    private String description;
    /** pending / approved / rejected */
    private String status;
    private BigDecimal refundAmount;
    private String note;
    private LocalDateTime createdAt;
    private LocalDateTime handledAt;
    private Long handlerId;
}
