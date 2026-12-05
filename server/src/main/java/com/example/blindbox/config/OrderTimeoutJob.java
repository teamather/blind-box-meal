package com.example.blindbox.config;

import com.example.blindbox.service.OrderService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * 订单超时定时处理（每 30 秒轮询一次）：
 *  - 待支付超过 15 分钟 → 自动取消
 *  - 待接单超过 15 分钟商家未接单 → 自动取消（全额退）
 *  - 顾客申请取消超过 5 分钟商家未响应 → 自动同意（顾客原因，退 90%）
 *  - 支付后超过 6 小时仍未到店核销（备餐中 / 已开盒待取餐）→ 自动取消（全额退）
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class OrderTimeoutJob {

    private final OrderService orderService;

    @Scheduled(fixedDelay = 30000)
    public void processTimeouts() {
        try {
            orderService.autoProcessTimeouts();
        } catch (Exception e) {
            log.error("订单超时自动处理失败", e);
        }
    }
}
