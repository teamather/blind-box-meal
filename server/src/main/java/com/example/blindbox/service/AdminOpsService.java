package com.example.blindbox.service;

import com.baomidou.mybatisplus.core.conditions.query.QueryWrapper;
import com.example.blindbox.common.UserContext;
import com.example.blindbox.dto.AfterSaleHandleRequest;
import com.example.blindbox.dto.ForceCancelRequest;
import com.example.blindbox.entity.*;
import com.example.blindbox.mapper.*;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.RequiredArgsConstructor;
import lombok.SneakyThrows;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDateTime;
import java.util.*;

/**
 * 管理员订单运营：强制取消 + 责任判定（写操作日志）、售后审批（部分/全额退款）。
 */
@Service
@RequiredArgsConstructor
public class AdminOpsService {

    private final OrdersMapper ordersMapper;
    private final UserMapper userMapper;
    private final ShopMapper shopMapper;
    private final BoxTierMapper boxTierMapper;
    private final AfterSaleMapper afterSaleMapper;
    private final AdminLogMapper adminLogMapper;
    private final OrderService orderService;
    private final ObjectMapper objectMapper = new ObjectMapper();

    // ========== 全平台订单 ==========

    @SneakyThrows
    public List<Map<String, Object>> listOrders(String status) {
        QueryWrapper<Orders> wrapper = new QueryWrapper<>();
        if (status != null && !status.isBlank()) {
            wrapper.eq("status", status);
        }
        wrapper.orderByDesc("created_at");
        List<Map<String, Object>> result = new ArrayList<>();
        for (Orders order : ordersMapper.selectList(wrapper)) {
            result.add(adminOrderMap(order));
        }
        return result;
    }

    @SneakyThrows
    private Map<String, Object> adminOrderMap(Orders order) {
        Map<String, Object> map = new HashMap<>();
        map.put("id", order.getId());
        map.put("orderNo", order.getOrderNo());
        map.put("status", order.getStatus());
        map.put("totalPrice", order.getTotalPrice());
        map.put("refundAmount", order.getRefundAmount());
        map.put("compensation", order.getCompensation());
        map.put("cancelSide", order.getCancelSide());
        map.put("liability", order.getLiability());
        map.put("cancelReason", order.getCancelReason());
        map.put("createdAt", order.getCreatedAt());
        map.put("paidAt", order.getPaidAt());
        map.put("cancelledAt", order.getCancelledAt());

        Shop shop = shopMapper.selectById(order.getShopId());
        map.put("shopName", shop == null ? "" : shop.getName());
        User customer = userMapper.selectById(order.getUserId());
        map.put("customer", customer == null ? "" : customer.getNickname());
        BoxTier tier = boxTierMapper.selectById(order.getTierId());
        map.put("tier", tier == null ? "" : tier.getTitle());
        return map;
    }

    // ========== 强制取消（盲盒未开阶段）+ 责任判定 ==========

    @Transactional
    public Map<String, Object> forceCancel(Long orderId, ForceCancelRequest req) {
        Orders order = ordersMapper.selectOne(new QueryWrapper<Orders>().eq("id", orderId).last("FOR UPDATE"));
        if (order == null) {
            throw new RuntimeException("订单不存在");
        }
        if (!OrderService.CANCELLABLE_STATES.contains(order.getStatus())) {
            throw new RuntimeException("当前状态（" + OrderService.statusText(order.getStatus())
                    + "）不可强制取消；盲盒已开启请走售后流程");
        }
        String liability = req.getLiability();
        if (liability == null || !Arrays.asList("customer", "merchant", "system").contains(liability)) {
            throw new RuntimeException("责任方必须为 customer / merchant / system");
        }

        boolean paid = order.getPaidAt() != null;
        BigDecimal refund = BigDecimal.ZERO;
        BigDecimal compensation = BigDecimal.ZERO;
        if (paid) {
            switch (liability) {
                case "customer":
                    refund = order.getTotalPrice().multiply(new BigDecimal("0.90")).setScale(2, RoundingMode.HALF_UP);
                    break;
                case "merchant":
                    refund = order.getTotalPrice();
                    compensation = OrderService.MERCHANT_COMPENSATION;
                    break;
                default:
                    refund = order.getTotalPrice();
            }
        }
        String note = req.getReason() == null ? "" : req.getReason().trim();
        if (note.length() > 180) {
            note = note.substring(0, 180) + "…";
        }
        // 顾客责任强制取消计入顾客风控，锁用户行与下单风控串行化
        if ("customer".equals(liability)) {
            userMapper.selectOne(new QueryWrapper<User>().eq("id", order.getUserId()).last("FOR UPDATE"));
        }
        String reason = "管理员强制取消（责任判定：" + liabilityText(liability) + "）" +
                (note.isEmpty() ? "" : "：" + note) +
                (paid ? "；退款 " + refund + " 元" + (compensation.signum() > 0 ? "，赔付 5 元券" : "") : "（未支付，无退款）");

        order.setStatus(OrderService.CANCELLED);
        order.setCancelSide("admin");
        order.setLiability(liability);
        order.setRefundAmount(refund);
        order.setCompensation(compensation);
        order.setCancelReason(reason);
        order.setCancelRequestAt(null);
        order.setCancelledAt(LocalDateTime.now());
        ordersMapper.updateById(order);
        if (paid) {
            orderService.restoreStock(order);
        }

        log("FORCE_CANCEL", orderId, reason);
        return adminOrderMap(order);
    }

    // ========== 售后处理 ==========

    @SneakyThrows
    public List<Map<String, Object>> listAfterSales() {
        List<AfterSale> list = afterSaleMapper.selectList(new QueryWrapper<AfterSale>().orderByDesc("created_at"));
        List<Map<String, Object>> result = new ArrayList<>();
        for (AfterSale as : list) {
            Map<String, Object> map = new HashMap<>();
            map.put("id", as.getId());
            map.put("orderId", as.getOrderId());
            map.put("reason", as.getReason());
            map.put("description", as.getDescription());
            map.put("status", as.getStatus());
            map.put("refundAmount", as.getRefundAmount());
            map.put("note", as.getNote());
            map.put("createdAt", as.getCreatedAt());
            map.put("handledAt", as.getHandledAt());
            Orders order = ordersMapper.selectById(as.getOrderId());
            map.put("orderNo", order == null ? "" : order.getOrderNo());
            map.put("totalPrice", order == null ? BigDecimal.ZERO : order.getTotalPrice());
            Shop shop = shopMapper.selectById(as.getShopId());
            map.put("shopName", shop == null ? "" : shop.getName());
            User customer = userMapper.selectById(as.getUserId());
            map.put("customer", customer == null ? "" : customer.getNickname());
            result.add(map);
        }
        return result;
    }

    @Transactional
    public Map<String, Object> handleAfterSale(Long afterSaleId, AfterSaleHandleRequest req) {
        AfterSale as = afterSaleMapper.selectOne(new QueryWrapper<AfterSale>().eq("id", afterSaleId).last("FOR UPDATE"));
        if (as == null) {
            throw new RuntimeException("售后申请不存在");
        }
        if (!"pending".equals(as.getStatus())) {
            throw new RuntimeException("该售后申请已处理");
        }
        Orders order = ordersMapper.selectById(as.getOrderId());
        if (order == null) {
            throw new RuntimeException("关联订单不存在");
        }
        boolean approve = req.getApprove() != null && req.getApprove();
        String note = req.getNote() == null ? "" : req.getNote().trim();
        if (note.length() > 400) {
            note = note.substring(0, 400) + "…";
        }
        if (approve) {
            if (req.getRefundAmount() == null) {
                throw new RuntimeException("退款金额须在 0 ~ 订单实付金额之间");
            }
            BigDecimal refund = req.getRefundAmount().setScale(2, RoundingMode.HALF_UP);
            if (refund.compareTo(BigDecimal.ZERO) <= 0 || refund.compareTo(order.getTotalPrice()) > 0) {
                throw new RuntimeException("退款金额须在 0 ~ 订单实付金额之间");
            }
            as.setStatus("approved");
            as.setRefundAmount(refund);
            as.setNote(note);
            as.setHandledAt(LocalDateTime.now());
            as.setHandlerId(UserContext.get().getId());
            afterSaleMapper.updateById(as);
            // 售后退款只退款不取消订单（质量问题部分/全额退）
            order.setRefundAmount(refund);
            order.setLiability("quality");
            ordersMapper.updateById(order);
            log("AFTER_SALE_APPROVE", order.getId(),
                    "售后通过，退款 " + refund + " 元" + (note.isEmpty() ? "" : "；备注：" + note));
        } else {
            as.setStatus("rejected");
            as.setNote(note);
            as.setHandledAt(LocalDateTime.now());
            as.setHandlerId(UserContext.get().getId());
            afterSaleMapper.updateById(as);
            log("AFTER_SALE_REJECT", order.getId(), note.isEmpty() ? "售后拒绝" : "售后拒绝；备注：" + note);
        }
        return listAfterSales().stream()
                .filter(m -> ((Number) m.get("id")).longValue() == afterSaleId)
                .findFirst().orElse(null);
    }

    // ========== 操作日志 ==========

    public List<Map<String, Object>> listLogs() {
        List<AdminLog> logs = adminLogMapper.selectList(new QueryWrapper<AdminLog>()
                .orderByDesc("id")
                .last("LIMIT 100"));
        List<Map<String, Object>> result = new ArrayList<>();
        for (AdminLog log : logs) {
            Map<String, Object> map = new HashMap<>();
            map.put("id", log.getId());
            map.put("username", log.getUsername());
            map.put("action", log.getAction());
            map.put("orderId", log.getOrderId());
            map.put("detail", log.getDetail());
            map.put("createdAt", log.getCreatedAt());
            result.add(map);
        }
        return result;
    }

    private void log(String action, Long orderId, String detail) {
        AdminLog log = new AdminLog();
        log.setAdminId(UserContext.get().getId());
        log.setUsername(UserContext.get().getUsername());
        log.setAction(action);
        log.setOrderId(orderId);
        log.setDetail(detail == null ? "" : detail);
        log.setCreatedAt(LocalDateTime.now());
        adminLogMapper.insert(log);
    }

    private String liabilityText(String liability) {
        switch (liability) {
            case "customer": return "顾客责任";
            case "merchant": return "商家责任";
            case "system": return "系统责任";
            default: return liability;
        }
    }

    @SneakyThrows
    private List<Map<String, Object>> parseDishes(String json) {
        return objectMapper.readValue(json == null ? "[]" : json, new TypeReference<List<Map<String, Object>>>() {});
    }
}
