package com.example.blindbox.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Data
@TableName("orders")
public class Orders {
    @TableId(type = IdType.AUTO)
    private Long id;
    private String orderNo;
    private Long userId;
    private Long shopId;
    private Long tierId;
    /** 下单时的每盒道数快照 */
    private Integer tierDishCount;
    // JSON 数组字符串：用户勾选的忌口
    private String taboos;
    private BigDecimal totalPrice;
    // pending(待支付)/to_accept(待接单)/preparing(备餐中)/cancel_pending(取消申请中)
    // /revealed(盲盒已开)/done(已完成)/cancelled(已取消)
    private String status;
    // JSON：支付时生成的出餐菜品快照 [{id,name,image,price}]
    private String dishes;
    private String pickupCode;
    private Integer hasReviewed;

    // ===== 取消/退款相关 =====
    /** 取消发起方 customer/merchant/system/admin */
    private String cancelSide;
    /** 责任判定 customer/merchant/system/quality */
    private String liability;
    /** 实际退款金额 */
    private BigDecimal refundAmount;
    /** 补偿金额（如商家原因赔付 5 元券，仅记录） */
    private BigDecimal compensation;
    private String cancelReason;
    /** 顾客申请取消时间（备餐中，5 分钟超时自动同意） */
    private LocalDateTime cancelRequestAt;

    private LocalDateTime createdAt;
    private LocalDateTime paidAt;
    private LocalDateTime cancelledAt;
    private LocalDateTime revealedAt;
    private LocalDateTime doneAt;
}
