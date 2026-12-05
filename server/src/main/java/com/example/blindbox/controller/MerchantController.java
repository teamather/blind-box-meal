package com.example.blindbox.controller;

import com.example.blindbox.common.Result;
import com.example.blindbox.common.UserContext;
import com.example.blindbox.dto.DishRequest;
import com.example.blindbox.dto.TierRequest;
import com.example.blindbox.dto.VerifyRequest;
import com.example.blindbox.entity.User;
import com.example.blindbox.entity.Shop;
import com.example.blindbox.service.MerchantService;
import com.example.blindbox.service.OrderService;
import lombok.RequiredArgsConstructor;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/merchant")
@RequiredArgsConstructor
public class MerchantController {

    private final MerchantService merchantService;
    private final OrderService orderService;

    private void checkMerchant() {
        User user = UserContext.get();
        if (!"merchant".equals(user.getRole())) {
            throw new RuntimeException("无权限访问商家接口");
        }
    }

    // ========== 菜品池 ==========

    @GetMapping("/shop")
    public Result<Shop> getShop() {
        checkMerchant();
        return Result.ok(merchantService.getShopByUserId(UserContext.get().getId()));
    }

    @GetMapping("/dishes")
    public Result<List<?>> listDishes() {
        checkMerchant();
        Long shopId = merchantService.getShopIdByUserId(UserContext.get().getId());
        return Result.ok(merchantService.listDishes(shopId));
    }

    @PostMapping("/dishes")
    public Result<?> addDish(@RequestBody DishRequest req) {
        checkMerchant();
        Long shopId = merchantService.getShopIdByUserId(UserContext.get().getId());
        return Result.ok(merchantService.addDish(shopId, req));
    }

    @PutMapping("/dishes/{id}")
    public Result<?> updateDish(@PathVariable Long id, @RequestBody DishRequest req) {
        checkMerchant();
        Long shopId = merchantService.getShopIdByUserId(UserContext.get().getId());
        return Result.ok(merchantService.updateDish(shopId, id, req));
    }

    @DeleteMapping("/dishes/{id}")
    public Result<?> deleteDish(@PathVariable Long id) {
        checkMerchant();
        Long shopId = merchantService.getShopIdByUserId(UserContext.get().getId());
        merchantService.deleteDish(shopId, id);
        return Result.ok();
    }

    @PostMapping("/dishes/import")
    public Result<Map<String, Object>> importDishes(@RequestParam("file") MultipartFile file) {
        checkMerchant();
        Long shopId = merchantService.getShopIdByUserId(UserContext.get().getId());
        return Result.ok(merchantService.importDishes(shopId, file));
    }

    @GetMapping("/dishes/export")
    public void exportDishes(HttpServletResponse response) {
        checkMerchant();
        Long shopId = merchantService.getShopIdByUserId(UserContext.get().getId());
        merchantService.exportDishes(shopId, response);
    }

    @GetMapping("/dishes/template")
    public void downloadTemplate(HttpServletResponse response) {
        checkMerchant();
        merchantService.downloadTemplate(response);
    }

    // ========== 盲盒档位 ==========

    @GetMapping("/tiers")
    public Result<List<?>> listTiers() {
        checkMerchant();
        Long shopId = merchantService.getShopIdByUserId(UserContext.get().getId());
        return Result.ok(merchantService.listTiers(shopId));
    }

    @PostMapping("/tiers")
    public Result<?> addTier(@RequestBody TierRequest req) {
        checkMerchant();
        Long shopId = merchantService.getShopIdByUserId(UserContext.get().getId());
        return Result.ok(merchantService.addTier(shopId, req));
    }

    @PutMapping("/tiers/{id}")
    public Result<?> updateTier(@PathVariable Long id, @RequestBody TierRequest req) {
        checkMerchant();
        Long shopId = merchantService.getShopIdByUserId(UserContext.get().getId());
        return Result.ok(merchantService.updateTier(shopId, id, req));
    }

    @DeleteMapping("/tiers/{id}")
    public Result<?> deleteTier(@PathVariable Long id) {
        checkMerchant();
        Long shopId = merchantService.getShopIdByUserId(UserContext.get().getId());
        merchantService.deleteTier(shopId, id);
        return Result.ok();
    }

    // ========== 订单与核销 ==========

    @GetMapping("/orders")
    public Result<List<Map<String, Object>>> listOrders(@RequestParam(required = false) String status) {
        checkMerchant();
        Long shopId = merchantService.getShopIdByUserId(UserContext.get().getId());
        return Result.ok(merchantService.listOrders(shopId, status));
    }

    /** 商家接单：待接单 → 备餐中 */
    @PostMapping("/orders/{id}/accept")
    public Result<?> acceptOrder(@PathVariable Long id) {
        checkMerchant();
        orderService.accept(merchantService.getShopIdByUserId(UserContext.get().getId()), id);
        return Result.ok();
    }

    /** 商家拒单：待接单 → 已取消（商家责任，全额退） */
    @PostMapping("/orders/{id}/reject")
    public Result<?> rejectOrder(@PathVariable Long id) {
        checkMerchant();
        orderService.rejectOrder(merchantService.getShopIdByUserId(UserContext.get().getId()), id);
        return Result.ok();
    }

    /** 备餐中商家直接取消（商家原因：全额退 + 5 元券补偿） */
    @PostMapping("/orders/{id}/cancel")
    public Result<?> merchantCancelOrder(@PathVariable Long id) {
        checkMerchant();
        orderService.merchantCancel(merchantService.getShopIdByUserId(UserContext.get().getId()), id);
        return Result.ok();
    }

    /** 商家响应顾客取消申请：?agree=true 同意 / false 拒绝 */
    @PostMapping("/orders/{id}/cancel-request/respond")
    public Result<?> respondCancelRequest(@PathVariable Long id, @RequestParam boolean agree) {
        checkMerchant();
        orderService.respondCancelRequest(merchantService.getShopIdByUserId(UserContext.get().getId()), id, agree);
        return Result.ok();
    }

    @PostMapping("/verify")
    public Result<Map<String, Object>> verify(@RequestBody VerifyRequest req) {
        checkMerchant();
        Long shopId = merchantService.getShopIdByUserId(UserContext.get().getId());
        return Result.ok(merchantService.verify(shopId, req));
    }

    @GetMapping("/stats")
    public Result<Map<String, Object>> stats() {
        checkMerchant();
        Long shopId = merchantService.getShopIdByUserId(UserContext.get().getId());
        return Result.ok(merchantService.stats(shopId));
    }
}
