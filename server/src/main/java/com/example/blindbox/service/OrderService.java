package com.example.blindbox.service;

import com.baomidou.mybatisplus.core.conditions.query.QueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.UpdateWrapper;
import com.example.blindbox.dto.OrderCreateRequest;
import com.example.blindbox.dto.ReviewRequest;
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
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.*;
import java.util.concurrent.ThreadLocalRandom;

/**
 * 订单服务 —— 状态机与取消/退款规则
 *
 * 状态机：pending(待支付) → to_accept(待接单) → preparing(备餐中/盲盒未开)
 *         → revealed(盲盒已开/待取餐) → done(已完成)
 *         preparing → cancel_pending(顾客申请取消) → cancelled / 回 preparing
 *         pending / to_accept → cancelled（顾客直接取消 / 商家拒单 / 系统超时）
 *
 * 取消分水岭：「盲盒开启(revealed)」前可取消，开启后不可取消仅可售后。
 * 退款规则：
 *   - pending（未支付）：取消不产生退款
 *   - to_accept（已支付未接单）：任意取消 → 全额原路退回
 *   - preparing 顾客原因（申请取消，商家同意或5分钟超时自动同意）：退90%，扣10%违约金
 *   - preparing 商家原因（商家直接取消）：全额退 + 5 元券补偿（记录）
 *   - 系统原因：全额退
 *   - revealed/done：不可取消，仅质量问题走售后（管理员审批部分/全额退款）
 *   - 支付后 6 小时仍未到店核销（preparing / revealed）：系统自动取消并全额退款
 */
@Service
@RequiredArgsConstructor
public class OrderService {

    public static final String PENDING = "pending";
    public static final String TO_ACCEPT = "to_accept";
    public static final String PREPARING = "preparing";
    public static final String CANCEL_PENDING = "cancel_pending";
    public static final String REVEALED = "revealed";
    public static final String DONE = "done";
    public static final String CANCELLED = "cancelled";

    /** 已支付（涉及金额）的状态集合 */
    public static final List<String> PAID_STATES = Arrays.asList(TO_ACCEPT, PREPARING, CANCEL_PENDING, REVEALED, DONE);
    /** 盲盒未开、可走取消流程的状态集合 */
    public static final List<String> CANCELLABLE_STATES = Arrays.asList(PENDING, TO_ACCEPT, PREPARING, CANCEL_PENDING);

    /** 顾客每日取消上限：超过当日禁止下单 */
    public static final int CUSTOMER_DAILY_CANCEL_LIMIT = 3;
    /** 商家每日主动取消（拒单+备餐中直接取消）上限 */
    public static final int MERCHANT_DAILY_CANCEL_LIMIT = 3;
    /** 商家赔付券金额（元），仅记录 */
    public static final BigDecimal MERCHANT_COMPENSATION = new BigDecimal("5.00");
    /** 支付后超过该小时数仍未到店核销，系统自动全额退款并结束订单 */
    public static final int UNUSED_AUTO_REFUND_HOURS = 6;

    private final OrdersMapper ordersMapper;
    private final BoxTierMapper boxTierMapper;
    private final DishMapper dishMapper;
    private final ShopMapper shopMapper;
    private final UserMapper userMapper;
    private final ReviewMapper reviewMapper;
    private final AfterSaleMapper afterSaleMapper;
    private final ObjectMapper objectMapper = new ObjectMapper();

    // ====================================================================
    // 下单 / 支付 / 开盒
    // ====================================================================

    @SneakyThrows
    @Transactional
    public Orders createOrder(Long userId, OrderCreateRequest req) {
        // 锁定用户行：限制单用户待支付订单数量，防止恶意批量下单/刷单
        userMapper.selectOne(new QueryWrapper<User>().eq("id", userId).last("FOR UPDATE"));
        Long pendingCount = ordersMapper.selectCount(new QueryWrapper<Orders>()
                .eq("user_id", userId)
                .eq("status", PENDING));
        if (pendingCount != null && pendingCount >= 5) {
            throw new RuntimeException("待支付订单过多，请先支付或取消后再下单");
        }
        // 风控：顾客当日取消（顾客责任/发起的取消）超限禁止下单；商家拒单等不计入
        Long todayCancelled = ordersMapper.selectCount(new QueryWrapper<Orders>()
                .eq("user_id", userId)
                .eq("status", CANCELLED)
                .and(w -> w.eq("cancel_side", "customer").or().eq("liability", "customer"))
                .ge("cancelled_at", LocalDate.now().atStartOfDay()));
        if (todayCancelled != null && todayCancelled >= CUSTOMER_DAILY_CANCEL_LIMIT) {
            throw new RuntimeException("今日取消订单已达 " + CUSTOMER_DAILY_CANCEL_LIMIT + " 次，当日不能再下单");
        }

        BoxTier tier = boxTierMapper.selectById(req.getTierId());
        if (tier == null || !tier.getShopId().equals(req.getShopId())) {
            throw new RuntimeException("盲盒档位不存在");
        }
        if (tier.getEnabled() == null || tier.getEnabled() != 1) {
            throw new RuntimeException("该档位已下架");
        }
        if (req.getExpectedPrice() != null && req.getExpectedPrice().compareTo(tier.getPrice()) != 0) {
            throw new RuntimeException("档位价格已更新，请刷新页面后重新下单");
        }
        if (req.getExpectedDishCount() != null && !req.getExpectedDishCount().equals(tier.getDishCount())) {
            throw new RuntimeException("档位配置已更新，请刷新页面后重新下单");
        }
        Shop shop = shopMapper.selectById(req.getShopId());
        if (shop == null) {
            throw new RuntimeException("店铺不存在");
        }
        User owner = userMapper.selectById(shop.getUserId());
        if (owner == null || (owner.getStatus() != null && owner.getStatus() == 0)) {
            throw new RuntimeException("店铺已停业");
        }

        // 预校验库存：上架且有库存且排除用户忌口后，可出餐菜品数须满足档位道数
        List<String> taboos = req.getTaboos() == null ? Collections.emptyList() : req.getTaboos();
        if (taboos.size() > 10) {
            throw new RuntimeException("忌口标签最多 10 个");
        }
        for (String taboo : taboos) {
            if (taboo == null || taboo.isBlank() || taboo.trim().length() > 20) {
                throw new RuntimeException("忌口标签不合法");
            }
        }
        List<Dish> available = findAvailableDishes(req.getShopId(), taboos);
        if (available.size() < tier.getDishCount()) {
            throw new RuntimeException("库存不足：当前可出餐菜品仅剩 " + available.size()
                    + " 道，无法满足每盒 " + tier.getDishCount() + " 道，请更换档位或减少忌口");
        }

        Orders order = new Orders();
        order.setOrderNo(generateOrderNo());
        order.setUserId(userId);
        order.setShopId(req.getShopId());
        order.setTierId(req.getTierId());
        order.setTierDishCount(tier.getDishCount());
        order.setTaboos(objectMapper.writeValueAsString(req.getTaboos() == null ? Collections.emptyList() : req.getTaboos()));
        order.setTotalPrice(tier.getPrice());
        order.setStatus(PENDING);
        order.setDishes("[]");
        order.setPickupCode("");
        order.setHasReviewed(0);
        order.setRefundAmount(BigDecimal.ZERO);
        order.setCompensation(BigDecimal.ZERO);
        ordersMapper.insert(order);
        return order;
    }

    /** 模拟支付：出餐抽菜 + 扣库存 + 写快照/取餐码（同一事务），订单进入「待接单」 */
    @SneakyThrows
    @Transactional
    public Orders pay(Long userId, Long orderId) {
        // 行锁：防止同一订单被并发支付导致重复扣库存/状态覆盖
        Orders order = lockOwnedOrder(userId, orderId);
        if (!PENDING.equals(order.getStatus())) {
            throw new RuntimeException("仅待支付订单可支付（当前状态：" + statusText(order.getStatus()) + "）");
        }

        BoxTier tier = boxTierMapper.selectById(order.getTierId());
        if (tier == null || tier.getEnabled() == null || tier.getEnabled() != 1) {
            throw new RuntimeException("该档位已下架，无法支付");
        }
        int needDishCount = order.getTierDishCount() == null ? tier.getDishCount() : order.getTierDishCount();
        List<String> taboos = objectMapper.readValue(order.getTaboos() == null ? "[]" : order.getTaboos(), new TypeReference<List<String>>() {});
        // 锁定店铺行：同店支付串行化，保证取餐码唯一且锁顺序统一（订单→店铺→菜品）
        Shop lockedShop = shopMapper.selectOne(new QueryWrapper<Shop>().eq("id", order.getShopId()).last("FOR UPDATE"));
        User shopOwner = lockedShop == null ? null : userMapper.selectById(lockedShop.getUserId());
        if (shopOwner == null || (shopOwner.getStatus() != null && shopOwner.getStatus() == 0)) {
            throw new RuntimeException("店铺已停业，无法支付");
        }
        List<Dish> candidates = findAvailableDishes(order.getShopId(), taboos);
        if (candidates.size() < needDishCount) {
            throw new RuntimeException("可出餐菜品不足，请更换档位或减少忌口");
        }

        Collections.shuffle(candidates);
        List<Dish> picked = new ArrayList<>(candidates.subList(0, needDishCount));

        // 按菜品 id 排序后逐条原子扣减：避免并发超卖（stock>0 条件更新）
        List<Dish> toDeduct = new ArrayList<>(picked);
        toDeduct.sort(Comparator.comparing(Dish::getId));
        for (Dish dish : toDeduct) {
            int rows = dishMapper.update(null, new UpdateWrapper<Dish>()
                    .eq("id", dish.getId())
                    .gt("stock", 0)
                    .setSql("stock = stock - 1"));
            if (rows == 0) {
                throw new RuntimeException("库存不足，请重新下单");
            }
        }

        List<Map<String, Object>> snapshot = new ArrayList<>();
        for (Dish dish : picked) {
            Map<String, Object> item = new HashMap<>();
            item.put("id", dish.getId());
            item.put("name", dish.getName());
            item.put("price", dish.getPrice());
            item.put("image", dish.getImage());
            snapshot.add(item);
        }

        order.setDishes(objectMapper.writeValueAsString(snapshot));
        order.setPickupCode(generatePickupCode(order.getShopId()));
        order.setStatus(TO_ACCEPT);
        order.setPaidAt(LocalDateTime.now());
        ordersMapper.updateById(order);
        return order;
    }

    /**
     * 开盒揭晓：待接单/备餐中（盲盒未开）可开盒；开盒后不可取消。
     *
     * 开盒前会复核快照里的每一道菜是否仍在售（菜品存在、属于本店、on_sale=1）。
     * 菜品在支付后被商家下架/删除的，从当前可售池（on_sale=1 且 stock>0，排除已用与忌口）重抽补足，
     * 保证开出来的菜一定是在售的。可售菜不足一盒时不再硬开，改为全额退款并结束订单。
     */
    @SneakyThrows
    @Transactional
    public Map<String, Object> reveal(Long userId, Long orderId) {
        Orders order = lockOwnedOrder(userId, orderId);
        if (!TO_ACCEPT.equals(order.getStatus()) && !PREPARING.equals(order.getStatus())) {
            throw new RuntimeException("当前状态不允许开盒（状态：" + statusText(order.getStatus()) + "）");
        }

        List<Map<String, Object>> snapshot = parseDishes(order.getDishes());
        // 1) 逐条复核快照菜品是否仍在售
        List<Long> snapshotIds = new ArrayList<>();
        for (Map<String, Object> item : snapshot) {
            Object id = item.get("id");
            if (id instanceof Number) {
                snapshotIds.add(((Number) id).longValue());
            }
        }
        Map<Long, Dish> liveById = new HashMap<>();
        if (!snapshotIds.isEmpty()) {
            for (Dish dish : dishMapper.selectBatchIds(snapshotIds)) {
                liveById.put(dish.getId(), dish);
            }
        }
        List<Map<String, Object>> validDishes = new ArrayList<>();
        List<Long> staleIds = new ArrayList<>();
        for (Map<String, Object> item : snapshot) {
            Object idObj = item.get("id");
            Dish live = idObj instanceof Number ? liveById.get(((Number) idObj).longValue()) : null;
            boolean stillOnSale = live != null
                    && live.getShopId() != null && live.getShopId().equals(order.getShopId())
                    && live.getOnSale() != null && live.getOnSale() == 1;
            if (stillOnSale) {
                validDishes.add(item);
            } else if (idObj instanceof Number) {
                staleIds.add(((Number) idObj).longValue());
            }
        }

        // 2) 失效菜品按当前可售池重抽补足（含快照本身道数不足的历史订单）
        int needDishCount = order.getTierDishCount() == null ? validDishes.size() : order.getTierDishCount();
        int missing = Math.max(staleIds.size(), needDishCount - validDishes.size());
        List<Dish> redrawn = new ArrayList<>();
        if (missing > 0) {
            List<String> taboos = objectMapper.readValue(order.getTaboos() == null ? "[]" : order.getTaboos(),
                    new TypeReference<List<String>>() {});
            Set<Long> usedIds = new HashSet<>();
            for (Map<String, Object> item : validDishes) {
                Object id = item.get("id");
                if (id instanceof Number) usedIds.add(((Number) id).longValue());
            }
            List<Dish> candidates = findAvailableDishes(order.getShopId(), taboos);
            candidates.removeIf(d -> usedIds.contains(d.getId()));
            Collections.shuffle(candidates);
            for (Dish dish : candidates) {
                if (redrawn.size() >= missing) {
                    break;
                }
                // 原子扣减：扣不到（刚被抢完/刚下架）就换下一道
                int rows = dishMapper.update(null, new UpdateWrapper<Dish>()
                        .eq("id", dish.getId())
                        .eq("on_sale", 1)
                        .gt("stock", 0)
                        .setSql("stock = stock - 1"));
                if (rows > 0) {
                    redrawn.add(dish);
                }
            }
            if (redrawn.size() < missing) {
                // 可售菜品凑不齐一盒：回补本次已扣的库存，整单全额退款并结束
                for (Dish dish : redrawn) {
                    dishMapper.update(null, new UpdateWrapper<Dish>()
                            .eq("id", dish.getId())
                            .setSql("stock = stock + 1"));
                }
                finishCancel(order, "system", "system", order.getTotalPrice(), BigDecimal.ZERO,
                        "开盒校验未通过：店铺可出餐菜品不足，系统自动取消并全额退款", true);
                Map<String, Object> failed = new HashMap<>();
                failed.put("id", order.getId());
                failed.put("status", order.getStatus());
                failed.put("dishes", Collections.emptyList());
                failed.put("refundAmount", order.getRefundAmount());
                failed.put("message", "店铺当前可出餐菜品不足，本单已自动取消并全额退款");
                return failed;
            }
        }

        // 3) 失效菜品占用的库存回补（已被删除的菜跳过）
        for (Long staleId : staleIds) {
            if (liveById.containsKey(staleId)) {
                dishMapper.update(null, new UpdateWrapper<Dish>()
                        .eq("id", staleId)
                        .setSql("stock = stock + 1"));
            }
        }

        // 4) 写回最终菜品快照并开盒
        List<Map<String, Object>> finalDishes = new ArrayList<>(validDishes);
        for (Dish dish : redrawn) {
            Map<String, Object> item = new HashMap<>();
            item.put("id", dish.getId());
            item.put("name", dish.getName());
            item.put("price", dish.getPrice());
            item.put("image", dish.getImage());
            finalDishes.add(item);
        }
        order.setDishes(objectMapper.writeValueAsString(finalDishes));
        order.setStatus(REVEALED);
        order.setRevealedAt(LocalDateTime.now());
        ordersMapper.updateById(order);

        Map<String, Object> result = new HashMap<>();
        result.put("id", order.getId());
        result.put("status", order.getStatus());
        result.put("pickupCode", order.getPickupCode());
        result.put("dishes", finalDishes);
        result.put("redrawn", !staleIds.isEmpty());
        return result;
    }

    // ====================================================================
    // 商家操作：接单 / 拒单 / 处理取消申请 / 备餐中直接取消
    // ====================================================================

    /** 商家接单：待接单 → 备餐中 */
    @Transactional
    public void accept(Long shopId, Long orderId) {
        Orders order = lockShopOrder(shopId, orderId);
        if (!TO_ACCEPT.equals(order.getStatus())) {
            throw new RuntimeException("仅待接单订单可接单");
        }
        order.setStatus(PREPARING);
        ordersMapper.updateById(order);
    }

    /** 商家拒单：待接单 → 已取消（商家责任，全额退） */
    @Transactional
    public void rejectOrder(Long shopId, Long orderId) {
        Orders order = lockShopOrder(shopId, orderId);
        if (!TO_ACCEPT.equals(order.getStatus())) {
            throw new RuntimeException("仅待接单订单可拒单");
        }
        checkMerchantDailyCancelLimit(shopId, "拒单");
        finishCancel(order, "merchant", "merchant", order.getTotalPrice(), BigDecimal.ZERO, "商家拒单（责任：商家，全额退款）");
    }

    /** 备餐中商家直接取消（商家原因：全额退 + 5 元券补偿） */
    @Transactional
    public void merchantCancel(Long shopId, Long orderId) {
        Orders order = lockShopOrder(shopId, orderId);
        if (!PREPARING.equals(order.getStatus())) {
            throw new RuntimeException("仅备餐中（盲盒未开）订单商家可取消");
        }
        checkMerchantDailyCancelLimit(shopId, "主动取消");
        finishCancel(order, "merchant", "merchant", order.getTotalPrice(), MERCHANT_COMPENSATION,
                "商家备餐中主动取消（责任：商家，全额退款并赔付 5 元券）");
    }

    /**
     * 商家响应顾客的取消申请：
     * agree=true 同意取消（顾客原因，退 90% 扣 10% 违约金）；agree=false 拒绝，订单回备餐中。
     */
    @Transactional
    public void respondCancelRequest(Long shopId, Long orderId, boolean agree) {
        Orders order = lockShopOrder(shopId, orderId);
        if (!CANCEL_PENDING.equals(order.getStatus())) {
            throw new RuntimeException("该订单没有待处理的取消申请");
        }
        if (agree) {
            BigDecimal refund = order.getTotalPrice().multiply(new BigDecimal("0.90")).setScale(2, RoundingMode.HALF_UP);
            finishCancel(order, "customer", "customer", refund, BigDecimal.ZERO,
                    "顾客申请取消，商家同意（顾客原因，退 90% 扣 10% 违约金）");
        } else {
            order.setStatus(PREPARING);
            order.setCancelRequestAt(null);
            ordersMapper.updateById(order);
        }
    }

    // ====================================================================
    // 顾客取消
    // ====================================================================

    /**
     * 顾客直接取消：待支付（未付款）直接取消；待接单（已付款未接单）全额原路退回；
     * 备餐中（盲盒未开）不可直接取消，需「申请取消」等待商家响应。
     */
    @Transactional
    public void cancel(Long userId, Long orderId) {
        Orders order = lockOwnedOrder(userId, orderId);
        if (PENDING.equals(order.getStatus())) {
            finishCancel(order, "customer", "customer", BigDecimal.ZERO, BigDecimal.ZERO, "顾客主动取消（未支付）");
            return;
        }
        if (TO_ACCEPT.equals(order.getStatus())) {
            finishCancel(order, "customer", "customer", order.getTotalPrice(), BigDecimal.ZERO,
                    "顾客主动取消（待接单，全额退款）");
            return;
        }
        throw new RuntimeException("当前状态不可直接取消（" + statusText(order.getStatus())
                + "）；备餐中（盲盒未开）请走「申请取消」，盲盒开启后请走「申请售后」");
    }

    /** 顾客申请取消（备餐中、盲盒未开）：进入 cancel_pending，等待商家 5 分钟内响应 */
    @Transactional
    public void applyCancel(Long userId, Long orderId) {
        Orders order = lockOwnedOrder(userId, orderId);
        if (!PREPARING.equals(order.getStatus())) {
            throw new RuntimeException("仅备餐中（盲盒未开）订单可申请取消");
        }
        order.setStatus(CANCEL_PENDING);
        order.setCancelRequestAt(LocalDateTime.now());
        ordersMapper.updateById(order);
    }

    // ====================================================================
    // 售后（盲盒开启后不可取消，质量问题可申请售后）
    // ====================================================================

    @Transactional
    public void applyAfterSale(Long userId, Long orderId, String reason, String description) {
        Orders order = lockOwnedOrder(userId, orderId);
        if (!REVEALED.equals(order.getStatus()) && !DONE.equals(order.getStatus())) {
            throw new RuntimeException("仅盲盒已开启或已完成的订单可申请售后");
        }
        Long exist = afterSaleMapper.selectCount(new QueryWrapper<AfterSale>().eq("order_id", orderId));
        if (exist != null && exist > 0) {
            throw new RuntimeException("该订单已提交过售后申请");
        }
        if (reason == null || reason.isBlank()) {
            throw new RuntimeException("请选择售后原因");
        }
        if (reason.trim().length() > 255) {
            throw new RuntimeException("售后原因不能超过 255 个字符");
        }
        String desc = description == null ? "" : description.trim();
        if (desc.length() > 500) {
            throw new RuntimeException("售后说明不能超过 500 个字符");
        }
        AfterSale as = new AfterSale();
        as.setOrderId(orderId);
        as.setUserId(userId);
        as.setShopId(order.getShopId());
        as.setReason(reason.trim());
        as.setDescription(desc);
        as.setStatus("pending");
        as.setRefundAmount(BigDecimal.ZERO);
        afterSaleMapper.insert(as);
    }

    // ====================================================================
    // 超时自动处理（定时任务轮询，30 秒一次）
    // ====================================================================

    @Transactional
    public void autoProcessTimeouts() {
        LocalDateTime now = LocalDateTime.now();
        // 1) 待支付 15 分钟未支付 → 系统自动取消
        for (Orders candidate : ordersMapper.selectList(new QueryWrapper<Orders>()
                .eq("status", PENDING)
                .lt("created_at", now.minusMinutes(15)))) {
            Orders o = lockOrder(candidate.getId());
            if (o == null || !PENDING.equals(o.getStatus())
                    || o.getCreatedAt() == null || !o.getCreatedAt().isBefore(now.minusMinutes(15))) {
                continue;
            }
            finishCancel(o, "system", "system", BigDecimal.ZERO, BigDecimal.ZERO, "超时未支付，系统自动取消");
        }
        // 2) 待接单 15 分钟商家未接单 → 系统自动取消（全额退）
        for (Orders candidate : ordersMapper.selectList(new QueryWrapper<Orders>()
                .eq("status", TO_ACCEPT)
                .lt("paid_at", now.minusMinutes(15)))) {
            Orders o = lockOrder(candidate.getId());
            if (o == null || !TO_ACCEPT.equals(o.getStatus())
                    || o.getPaidAt() == null || !o.getPaidAt().isBefore(now.minusMinutes(15))) {
                continue;
            }
            finishCancel(o, "system", "system", o.getTotalPrice(), BigDecimal.ZERO, "商家超时未接单，系统自动取消（全额退款）");
        }
        // 3) 顾客申请取消 5 分钟商家未响应 → 系统自动同意（顾客原因，退 90%）
        for (Orders candidate : ordersMapper.selectList(new QueryWrapper<Orders>()
                .eq("status", CANCEL_PENDING)
                .lt("cancel_request_at", now.minusMinutes(5)))) {
            Orders o = lockOrder(candidate.getId());
            if (o == null || !CANCEL_PENDING.equals(o.getStatus())
                    || o.getCancelRequestAt() == null || !o.getCancelRequestAt().isBefore(now.minusMinutes(5))) {
                continue;
            }
            BigDecimal refund = o.getTotalPrice().multiply(new BigDecimal("0.90")).setScale(2, RoundingMode.HALF_UP);
            finishCancel(o, "system", "customer", refund, BigDecimal.ZERO,
                    "商家超时未响应取消申请，系统自动同意（顾客原因，退 90% 扣 10% 违约金）");
        }
        // 4) 已支付超过 6 小时仍未到店核销（含已开盒待取餐）→ 系统自动取消并全额退款
        LocalDateTime refundDeadline = now.minusHours(UNUSED_AUTO_REFUND_HOURS);
        for (Orders candidate : ordersMapper.selectList(new QueryWrapper<Orders>()
                .in("status", Arrays.asList(PREPARING, REVEALED))
                .isNull("done_at")
                .lt("paid_at", refundDeadline))) {
            Orders o = lockOrder(candidate.getId());
            if (o == null
                    || (!PREPARING.equals(o.getStatus()) && !REVEALED.equals(o.getStatus()))
                    || o.getDoneAt() != null
                    || o.getPaidAt() == null
                    || !o.getPaidAt().isBefore(refundDeadline)) {
                continue;
            }
            // 已开盒的订单菜品已按单备餐/出餐，作废时不再回补库存；未开盒的取消后库存可回补
            boolean revealed = REVEALED.equals(o.getStatus());
            finishCancel(o, "system", "system", o.getTotalPrice(), BigDecimal.ZERO,
                    "支付后 " + UNUSED_AUTO_REFUND_HOURS + " 小时未到店核销，系统自动取消并全额退款", !revealed);
        }
    }

    // ====================================================================
    // 查询 / 订单映射
    // ====================================================================

    @SneakyThrows
    public List<Map<String, Object>> listOrders(Long userId, String status) {
        QueryWrapper<Orders> wrapper = new QueryWrapper<Orders>().eq("user_id", userId);
        if (status != null && !status.isBlank()) {
            wrapper.eq("status", status);
        }
        wrapper.orderByDesc("created_at");
        List<Map<String, Object>> result = new ArrayList<>();
        for (Orders order : ordersMapper.selectList(wrapper)) {
            result.add(buildOrderMap(order));
        }
        return result;
    }

    @SneakyThrows
    public Map<String, Object> getOrderDetail(Long userId, Long orderId) {
        return buildOrderMap(getOwnedOrder(userId, orderId));
    }

    /** 订单对外映射：盲盒开启前（pending/to_accept/preparing/cancel_pending）不泄露菜品与取餐码 */
    @SneakyThrows
    public Map<String, Object> buildOrderMap(Orders order) {
        Map<String, Object> map = new HashMap<>();
        map.put("id", order.getId());
        map.put("orderNo", order.getOrderNo());
        map.put("status", order.getStatus());
        map.put("totalPrice", order.getTotalPrice());
        map.put("taboos", objectMapper.readValue(order.getTaboos() == null ? "[]" : order.getTaboos(), new TypeReference<List<String>>() {}));
        map.put("hasReviewed", order.getHasReviewed());

        map.put("cancelSide", order.getCancelSide());
        map.put("liability", order.getLiability());
        map.put("refundAmount", order.getRefundAmount());
        map.put("compensation", order.getCompensation());
        map.put("cancelReason", order.getCancelReason());
        map.put("cancelRequestAt", order.getCancelRequestAt());

        map.put("createdAt", order.getCreatedAt());
        map.put("paidAt", order.getPaidAt());
        map.put("cancelledAt", order.getCancelledAt());
        map.put("revealedAt", order.getRevealedAt());
        map.put("doneAt", order.getDoneAt());

        Shop shop = shopMapper.selectById(order.getShopId());
        map.put("shopName", shop == null ? "" : shop.getName());
        BoxTier tier = boxTierMapper.selectById(order.getTierId());
        map.put("tierTitle", tier == null ? "" : tier.getTitle());
        int dishCount = order.getTierDishCount() != null
                ? order.getTierDishCount()
                : (tier == null ? 1 : tier.getDishCount());
        map.put("tierDishCount", dishCount);

        // 盲盒保密：仅盲盒开启（revealed/done）后返回菜品与取餐码
        boolean opened = REVEALED.equals(order.getStatus()) || DONE.equals(order.getStatus());
        if (opened) {
            map.put("pickupCode", order.getPickupCode());
            map.put("dishes", parseDishes(order.getDishes()));
        } else {
            map.put("pickupCode", "");
            map.put("dishes", Collections.emptyList());
        }
        AfterSale afterSale = afterSaleMapper.selectOne(new QueryWrapper<AfterSale>().eq("order_id", order.getId()));
        map.put("afterSale", afterSale == null ? null : afterSale.getStatus());
        return map;
    }

    @SneakyThrows
    @Transactional
    public void review(Long userId, Long orderId, ReviewRequest req) {
        Orders order = lockOwnedOrder(userId, orderId);
        if (!DONE.equals(order.getStatus())) {
            throw new RuntimeException("订单未完成，无法评价");
        }
        if (order.getHasReviewed() != null && order.getHasReviewed() == 1) {
            throw new RuntimeException("订单已评价");
        }
        if (req.getRating() == null || req.getRating() < 1 || req.getRating() > 5) {
            throw new RuntimeException("评分应为 1~5 星");
        }
        String content = req.getContent() == null ? "" : req.getContent().trim();
        if (content.length() > 500) {
            throw new RuntimeException("评价内容不能超过 500 个字符");
        }
        List<String> images = req.getImages() == null ? Collections.emptyList() : req.getImages();
        if (images.size() > 3) {
            throw new RuntimeException("评价图片最多 3 张");
        }
        for (String image : images) {
            if (image == null || image.length() > 500) {
                throw new RuntimeException("评价图片地址不合法");
            }
        }
        try {
            if (objectMapper.writeValueAsString(images).length() > 1500) {
                throw new RuntimeException("评价图片总长度过大，请减少图片数量");
            }
        } catch (RuntimeException e) {
            throw e;
        } catch (Exception e) {
            throw new RuntimeException("评价图片格式不正确");
        }
        Review review = new Review();
        review.setOrderId(orderId);
        review.setUserId(userId);
        review.setShopId(order.getShopId());
        review.setRating(req.getRating());
        review.setContent(content);
        review.setImages(objectMapper.writeValueAsString(images));
        reviewMapper.insert(review);
        order.setHasReviewed(1);
        ordersMapper.updateById(order);
    }

    // ====================================================================
    // 内部工具
    // ====================================================================

    /** 商家每日主动取消（拒单/直接取消）风控 */
    private void checkMerchantDailyCancelLimit(Long shopId, String op) {
        // 锁定店铺行，避免并发拒单/取消同时通过风控计数
        shopMapper.selectOne(new QueryWrapper<Shop>().eq("id", shopId).last("FOR UPDATE"));
        Long cnt = ordersMapper.selectCount(new QueryWrapper<Orders>()
                .eq("shop_id", shopId)
                .eq("status", CANCELLED)
                .eq("cancel_side", "merchant")
                .ge("cancelled_at", LocalDate.now().atStartOfDay()));
        if (cnt != null && cnt >= MERCHANT_DAILY_CANCEL_LIMIT) {
            throw new RuntimeException("商家今日主动取消已达 " + MERCHANT_DAILY_CANCEL_LIMIT
                    + " 次，已触发风控，今日不能再" + op + "（请联系管理员）");
        }
    }

    private void finishCancel(Orders order, String side, String liability, BigDecimal refund, BigDecimal compensation, String reason) {
        finishCancel(order, side, liability, refund, compensation, reason, true);
    }

    /**
     * @param restoreStock 是否把支付时扣掉的库存加回来。已开盒（菜品已按单备餐/出餐）的作废场景传 false，
     *                     避免把实际已消耗的份数当作可售库存再次卖出
     */
    private void finishCancel(Orders order, String side, String liability, BigDecimal refund, BigDecimal compensation,
                              String reason, boolean restoreStock) {
        // 顾客责任取消会影响“当日取消次数”风控：锁用户行，与下单风控计数串行化
        if ("customer".equals(side) || "customer".equals(liability)) {
            userMapper.selectOne(new QueryWrapper<User>().eq("id", order.getUserId()).last("FOR UPDATE"));
        }
        // 已支付订单在盲盒未开前取消：把支付时扣掉的库存加回来
        if (restoreStock) {
            restoreStock(order);
        }
        order.setStatus(CANCELLED);
        order.setCancelSide(side);
        order.setLiability(liability);
        order.setRefundAmount(refund == null ? BigDecimal.ZERO : refund);
        order.setCompensation(compensation == null ? BigDecimal.ZERO : compensation);
        order.setCancelReason(reason);
        order.setCancelRequestAt(null);
        order.setCancelledAt(LocalDateTime.now());
        ordersMapper.updateById(order);
    }

    /** 恢复订单占用的菜品库存（仅已支付且未开盒的订单；由调用方保证锁/事务） */
    @SneakyThrows
    public void restoreStock(Orders order) {
        if (order.getPaidAt() == null) {
            return;
        }
        List<Map<String, Object>> dishes = parseDishes(order.getDishes());
        List<Long> ids = new ArrayList<>();
        for (Map<String, Object> d : dishes) {
            Object id = d.get("id");
            if (id instanceof Number) {
                ids.add(((Number) id).longValue());
            }
        }
        Collections.sort(ids);
        for (Long id : ids) {
            dishMapper.update(null, new UpdateWrapper<Dish>()
                    .eq("id", id)
                    .setSql("stock = stock + 1"));
        }
    }

    private Orders getOwnedOrder(Long userId, Long orderId) {
        Orders order = ordersMapper.selectById(orderId);
        if (order == null || !order.getUserId().equals(userId)) {
            throw new RuntimeException("订单不存在");
        }
        return order;
    }

    /** 事务内锁定订单行，避免并发支付/取消/开盒/评价等状态竞态 */
    private Orders lockOwnedOrder(Long userId, Long orderId) {
        Orders order = lockOrder(orderId);
        if (order == null || !order.getUserId().equals(userId)) {
            throw new RuntimeException("订单不存在");
        }
        return order;
    }

    private Orders lockShopOrder(Long shopId, Long orderId) {
        Orders order = lockOrder(orderId);
        if (order == null || !order.getShopId().equals(shopId)) {
            throw new RuntimeException("订单不存在或不属于本店");
        }
        return order;
    }

    private Orders lockOrder(Long orderId) {
        return ordersMapper.selectOne(new QueryWrapper<Orders>().eq("id", orderId).last("FOR UPDATE"));
    }

    @SneakyThrows
    private List<Map<String, Object>> parseDishes(String json) {
        return objectMapper.readValue(json == null || json.isBlank() ? "[]" : json, new TypeReference<List<Map<String, Object>>>() {});
    }

    public static String statusText(String status) {
        if (status == null) return "";
        switch (status) {
            case PENDING: return "待支付";
            case TO_ACCEPT: return "待接单";
            case PREPARING: return "备餐中";
            case CANCEL_PENDING: return "取消申请中";
            case REVEALED: return "盲盒已开启/待取餐";
            case DONE: return "已完成";
            case CANCELLED: return "已取消";
            default: return status;
        }
    }

    /** 查询某店当前可出餐的菜品：on_sale=1 且 stock>0，且未命中用户忌口标签 */
    @SneakyThrows
    private List<Dish> findAvailableDishes(Long shopId, List<String> taboos) {
        List<Dish> dishes = dishMapper.selectList(new QueryWrapper<Dish>()
                .eq("shop_id", shopId)
                .eq("on_sale", 1)
                .gt("stock", 0));
        List<Dish> result = new ArrayList<>();
        for (Dish dish : dishes) {
            List<String> dishTaboos = objectMapper.readValue(dish.getTabooTags() == null ? "[]" : dish.getTabooTags(), new TypeReference<List<String>>() {});
            boolean conflict = false;
            for (String t : taboos) {
                if (dishTaboos.contains(t)) {
                    conflict = true;
                    break;
                }
            }
            if (!conflict) {
                result.add(dish);
            }
        }
        return result;
    }

    private String generateOrderNo() {
        String timestamp = LocalDateTime.now().format(DateTimeFormatter.ofPattern("yyyyMMddHHmmssSSS"));
        int random = ThreadLocalRandom.current().nextInt(100000000, 1000000000);
        return timestamp + random;
    }

    private String generatePickupCode(Long shopId) {
        LocalDate today = LocalDate.now();
        LocalDateTime start = today.atStartOfDay();
        LocalDateTime end = today.plusDays(1).atStartOfDay();
        // 当日所有已支付订单 + 跨天仍未完成的订单，取餐码均不可重复（避免核销时按码查到多条）
        List<Orders> sameDay = ordersMapper.selectList(new QueryWrapper<Orders>()
                .eq("shop_id", shopId)
                .ge("paid_at", start)
                .lt("paid_at", end)
                .isNotNull("pickup_code")
                .ne("pickup_code", ""));
        List<Orders> active = ordersMapper.selectList(new QueryWrapper<Orders>()
                .eq("shop_id", shopId)
                .in("status", Arrays.asList(TO_ACCEPT, PREPARING, CANCEL_PENDING, REVEALED))
                .isNotNull("pickup_code")
                .ne("pickup_code", ""));
        Set<String> existing = new HashSet<>();
        for (Orders o : sameDay) existing.add(o.getPickupCode());
        for (Orders o : active) existing.add(o.getPickupCode());
        String code;
        do {
            int num = ThreadLocalRandom.current().nextInt(100000, 1000000);
            code = String.valueOf(num);
        } while (existing.contains(code));
        return code;
    }
}
