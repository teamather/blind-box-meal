package com.example.blindbox.controller;

import com.example.blindbox.common.Result;
import com.example.blindbox.common.UserContext;
import com.example.blindbox.dto.AfterSaleRequest;
import com.example.blindbox.dto.OrderCreateRequest;
import com.example.blindbox.dto.ReviewRequest;
import com.example.blindbox.service.OrderService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/orders")
@RequiredArgsConstructor
public class OrderController {

    private final OrderService orderService;

    private Long currentUserId() {
        return UserContext.get().getId();
    }

    private void checkCustomer() {
        if (!"customer".equals(UserContext.get().getRole())) {
            throw new RuntimeException("无权限访问顾客接口");
        }
    }

    @PostMapping
    public Result<Map<String, Object>> createOrder(@RequestBody OrderCreateRequest req) {
        checkCustomer();
        return Result.ok(orderService.buildOrderMap(orderService.createOrder(currentUserId(), req)));
    }

    /** 模拟支付：待支付 → 待接单（同时完成盲盒出餐快照与扣库存） */
    @PostMapping("/{id}/pay")
    public Result<Map<String, Object>> pay(@PathVariable Long id) {
        checkCustomer();
        return Result.ok(orderService.buildOrderMap(orderService.pay(currentUserId(), id)));
    }

    /** 开盒揭晓：仅待接单/备餐中（盲盒未开）可开盒 */
    @PostMapping("/{id}/reveal")
    public Result<Map<String, Object>> reveal(@PathVariable Long id) {
        checkCustomer();
        return Result.ok(orderService.reveal(currentUserId(), id));
    }

    /** 顾客直接取消：待支付（无退款）/ 待接单（全额退款） */
    @PostMapping("/{id}/cancel")
    public Result<?> cancel(@PathVariable Long id) {
        checkCustomer();
        orderService.cancel(currentUserId(), id);
        return Result.ok();
    }

    /** 顾客申请取消：仅备餐中（盲盒未开），等待商家 5 分钟内响应 */
    @PostMapping("/{id}/cancel-request")
    public Result<?> applyCancel(@PathVariable Long id) {
        checkCustomer();
        orderService.applyCancel(currentUserId(), id);
        return Result.ok();
    }

    /** 申请售后：盲盒开启/已完成订单（质量问题） */
    @PostMapping("/{id}/after-sale")
    public Result<?> applyAfterSale(@PathVariable Long id, @RequestBody AfterSaleRequest req) {
        checkCustomer();
        orderService.applyAfterSale(currentUserId(), id, req.getReason(), req.getDescription());
        return Result.ok();
    }

    @GetMapping
    public Result<List<Map<String, Object>>> listOrders(@RequestParam(required = false) String status) {
        checkCustomer();
        return Result.ok(orderService.listOrders(currentUserId(), status));
    }

    @GetMapping("/{id}")
    public Result<Map<String, Object>> getOrderDetail(@PathVariable Long id) {
        checkCustomer();
        return Result.ok(orderService.getOrderDetail(currentUserId(), id));
    }

    @PostMapping("/{id}/review")
    public Result<?> review(@PathVariable Long id, @RequestBody ReviewRequest req) {
        checkCustomer();
        orderService.review(currentUserId(), id, req);
        return Result.ok();
    }
}
