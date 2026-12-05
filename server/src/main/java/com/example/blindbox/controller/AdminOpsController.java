package com.example.blindbox.controller;

import com.example.blindbox.common.Result;
import com.example.blindbox.common.UserContext;
import com.example.blindbox.dto.AfterSaleHandleRequest;
import com.example.blindbox.dto.ForceCancelRequest;
import com.example.blindbox.entity.User;
import com.example.blindbox.service.AdminOpsService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

/**
 * 管理员订单运营：全平台订单查看、强制取消（含责任判定与日志）、售后审批、操作日志。
 */
@RestController
@RequestMapping("/api/admin")
@RequiredArgsConstructor
public class AdminOpsController {

    private final AdminOpsService adminOpsService;

    private void checkAdmin() {
        User user = UserContext.get();
        if (!"admin".equals(user.getRole())) {
            throw new RuntimeException("无权限访问管理员接口");
        }
    }

    @GetMapping("/orders")
    public Result<List<Map<String, Object>>> listOrders(@RequestParam(required = false) String status) {
        checkAdmin();
        return Result.ok(adminOpsService.listOrders(status));
    }

    /** 强制取消（盲盒未开阶段）+ 责任判定，写操作日志 */
    @PostMapping("/orders/{id}/force-cancel")
    public Result<Map<String, Object>> forceCancel(@PathVariable Long id, @RequestBody ForceCancelRequest req) {
        checkAdmin();
        return Result.ok(adminOpsService.forceCancel(id, req));
    }

    @GetMapping("/after-sales")
    public Result<List<Map<String, Object>>> listAfterSales() {
        checkAdmin();
        return Result.ok(adminOpsService.listAfterSales());
    }

    /** 售后审批：approve=true 需给退款金额（部分/全额） */
    @PostMapping("/after-sales/{id}/handle")
    public Result<Map<String, Object>> handleAfterSale(@PathVariable Long id, @RequestBody AfterSaleHandleRequest req) {
        checkAdmin();
        return Result.ok(adminOpsService.handleAfterSale(id, req));
    }

    @GetMapping("/logs")
    public Result<List<Map<String, Object>>> listLogs() {
        checkAdmin();
        return Result.ok(adminOpsService.listLogs());
    }
}
