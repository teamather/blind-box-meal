package com.example.blindbox.service;

import com.baomidou.mybatisplus.core.conditions.query.QueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.UpdateWrapper;
import com.example.blindbox.dto.DishRequest;
import com.example.blindbox.dto.TierRequest;
import com.example.blindbox.dto.VerifyRequest;
import com.example.blindbox.entity.*;
import com.example.blindbox.mapper.*;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.RequiredArgsConstructor;
import lombok.SneakyThrows;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import jakarta.servlet.http.HttpServletResponse;
import org.apache.poi.ss.usermodel.*;
import org.apache.poi.xssf.usermodel.XSSFWorkbook;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.*;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class MerchantService {

    private final ShopMapper shopMapper;
    private final DishMapper dishMapper;
    private final BoxTierMapper boxTierMapper;
    private final OrdersMapper ordersMapper;
    private final UserMapper userMapper;
    private final ReviewMapper reviewMapper;
    private final ObjectMapper objectMapper = new ObjectMapper();

    public Long getShopIdByUserId(Long userId) {
        Shop shop = shopMapper.selectOne(new QueryWrapper<Shop>().eq("user_id", userId));
        if (shop == null) {
            throw new RuntimeException("当前账号未绑定店铺");
        }
        return shop.getId();
    }

    public Shop getShopByUserId(Long userId) {
        Shop shop = shopMapper.selectOne(new QueryWrapper<Shop>().eq("user_id", userId));
        if (shop == null) {
            throw new RuntimeException("当前账号未绑定店铺");
        }
        return shop;
    }

    // ========== 菜品池 ==========

    public List<Dish> listDishes(Long shopId) {
        return dishMapper.selectList(new QueryWrapper<Dish>()
                .eq("shop_id", shopId)
                .orderByDesc("created_at"));
    }

    public Dish getDish(Long shopId, Long dishId) {
        Dish dish = dishMapper.selectById(dishId);
        if (dish == null || !dish.getShopId().equals(shopId)) {
            throw new RuntimeException("菜品不存在");
        }
        return dish;
    }

    @SneakyThrows
    @Transactional
    public Dish addDish(Long shopId, DishRequest req) {
        validateDishRequest(req, true);
        Dish dish = new Dish();
        dish.setShopId(shopId);
        dish.setName(req.getName().trim());
        dish.setPrice(req.getPrice());
        dish.setImage(req.getImage() == null ? "" : req.getImage().trim());
        dish.setStock(req.getStock() == null ? 0 : req.getStock());
        dish.setTabooTags(objectMapper.writeValueAsString(req.getTabooTags() == null ? Collections.emptyList() : req.getTabooTags()));
        dish.setOnSale(req.getOnSale() == null ? 1 : req.getOnSale());
        dishMapper.insert(dish);
        return dish;
    }

    @SneakyThrows
    @Transactional
    public Dish updateDish(Long shopId, Long dishId, DishRequest req) {
        validateDishRequest(req, false);
        Dish dish = getDish(shopId, dishId);
        UpdateWrapper<Dish> wrapper = new UpdateWrapper<Dish>()
                .eq("id", dishId)
                .eq("shop_id", shopId);
        boolean changed = false;
        if (req.getName() != null) {
            wrapper.set("name", req.getName().trim());
            changed = true;
        }
        if (req.getPrice() != null) {
            wrapper.set("price", req.getPrice());
            changed = true;
        }
        if (req.getImage() != null) {
            wrapper.set("image", req.getImage().trim());
            changed = true;
        }
        if (req.getStock() != null) {
            wrapper.set("stock", req.getStock());
            changed = true;
        }
        if (req.getTabooTags() != null) {
            wrapper.set("taboo_tags", objectMapper.writeValueAsString(req.getTabooTags()));
            changed = true;
        }
        if (req.getOnSale() != null) {
            wrapper.set("on_sale", req.getOnSale());
            changed = true;
        }
        if (changed) {
            dishMapper.update(null, wrapper);
            dish = getDish(shopId, dishId);
        }
        return dish;
    }

    @Transactional
    public void deleteDish(Long shopId, Long dishId) {
        getDish(shopId, dishId);
        dishMapper.deleteById(dishId);
    }

    private void validateDishRequest(DishRequest req, boolean create) {
        if (create || req.getName() != null) {
            if (req.getName() == null || req.getName().trim().isEmpty()) {
                throw new RuntimeException("菜品名称不能为空");
            }
            if (req.getName().trim().length() > 100) {
                throw new RuntimeException("菜品名称不能超过 100 个字符");
            }
        }
        if (create || req.getPrice() != null) {
            if (req.getPrice() == null || req.getPrice().compareTo(BigDecimal.ZERO) < 0
                    || req.getPrice().compareTo(new BigDecimal("99999999.99")) > 0) {
                throw new RuntimeException("价格需在 0 ~ 99999999.99 之间");
            }
        }
        if (req.getStock() != null && (req.getStock() < 0 || req.getStock() > 1000000)) {
            throw new RuntimeException("库存需在 0 ~ 1000000 之间");
        }
        if (req.getImage() != null && req.getImage().trim().length() > 500) {
            throw new RuntimeException("图片地址不能超过 500 个字符");
        }
        List<String> tags = req.getTabooTags();
        if (tags != null) {
            if (tags.size() > 20) {
                throw new RuntimeException("忌口标签最多 20 个");
            }
            for (String tag : tags) {
                if (tag == null || tag.trim().length() > 20) {
                    throw new RuntimeException("单个忌口标签不能超过 20 个字符");
                }
            }
        }
    }

    // ========== 菜品池批量导入导出 ==========

    @SneakyThrows
    @Transactional(rollbackFor = Exception.class)
    public Map<String, Object> importDishes(Long shopId, MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw new RuntimeException("请选择 Excel 文件");
        }
        String original = file.getOriginalFilename();
        String lowerName = original == null ? "" : original.toLowerCase(Locale.ROOT);
        if (!(lowerName.endsWith(".xlsx") || lowerName.endsWith(".xls"))) {
            throw new RuntimeException("请上传 .xls 或 .xlsx 格式的 Excel 文件");
        }

        List<String> errors = new ArrayList<>();
        List<Dish> toInsert = new ArrayList<>();

        try (InputStream is = file.getInputStream();
             Workbook workbook = WorkbookFactory.create(is)) {
            Sheet sheet = workbook.getSheetAt(0);
            if (sheet.getLastRowNum() > 1000) {
                throw new RuntimeException("单次最多导入 1000 条菜品，请拆分文件后再导入");
            }
            int success = 0;

            for (int i = 1; i <= sheet.getLastRowNum(); i++) {
                Row row = sheet.getRow(i);
                if (row == null) continue;

                String name = getCellString(row.getCell(0));
                String priceStr = getCellString(row.getCell(1));
                String stockStr = getCellString(row.getCell(2));
                String tabooStr = getCellString(row.getCell(3));
                String image = getCellString(row.getCell(4));
                String onSaleStr = getCellString(row.getCell(5));

                if (name == null || name.isBlank()) {
                    errors.add("第 " + (i + 1) + " 行：名称不能为空");
                    continue;
                }
                if (name.trim().length() > 100) {
                    errors.add("第 " + (i + 1) + " 行：名称不能超过 100 个字符");
                    continue;
                }
                if (priceStr == null || priceStr.isBlank()) {
                    errors.add("第 " + (i + 1) + " 行：价格不能为空");
                    continue;
                }
                if (stockStr == null || stockStr.isBlank()) {
                    errors.add("第 " + (i + 1) + " 行：库存不能为空");
                    continue;
                }

                BigDecimal price;
                Integer stock;
                try {
                    price = new BigDecimal(priceStr.trim());
                    if (price.compareTo(BigDecimal.ZERO) < 0 || price.compareTo(new BigDecimal("99999999.99")) > 0) {
                        throw new RuntimeException();
                    }
                } catch (Exception e) {
                    errors.add("第 " + (i + 1) + " 行：价格需在 0 ~ 99999999.99 之间");
                    continue;
                }
                try {
                    stock = Integer.parseInt(stockStr.trim());
                    if (stock < 0 || stock > 1000000) throw new RuntimeException();
                } catch (Exception e) {
                    errors.add("第 " + (i + 1) + " 行：库存必须为 0 ~ 1000000 的整数");
                    continue;
                }

                List<String> tabooTags = new ArrayList<>();
                if (tabooStr != null && !tabooStr.isBlank()) {
                    tabooTags = Arrays.stream(tabooStr.split("[、,，]"))
                            .map(String::trim)
                            .filter(s -> !s.isEmpty())
                            .collect(Collectors.toList());
                }
                if (tabooTags.size() > 20 || tabooTags.stream().anyMatch(t -> t.length() > 20)) {
                    errors.add("第 " + (i + 1) + " 行：忌口标签最多 20 个且单个不超过 20 字");
                    continue;
                }
                String tagsJson = objectMapper.writeValueAsString(tabooTags);
                if (tagsJson.length() > 500) {
                    errors.add("第 " + (i + 1) + " 行：忌口标签总长度过大");
                    continue;
                }
                if (image != null && image.trim().length() > 500) {
                    errors.add("第 " + (i + 1) + " 行：图片地址不能超过 500 个字符");
                    continue;
                }

                int onSale = 1;
                if (onSaleStr != null && !onSaleStr.isBlank()) {
                    onSale = "0".equals(onSaleStr.trim()) || "下架".equals(onSaleStr.trim()) ? 0 : 1;
                }

                Dish dish = new Dish();
                dish.setShopId(shopId);
                dish.setName(name.trim());
                dish.setPrice(price);
                dish.setStock(stock);
                dish.setTabooTags(tagsJson);
                dish.setImage(image == null ? "" : image.trim());
                dish.setOnSale(onSale);
                toInsert.add(dish);
            }

            if (!errors.isEmpty() && toInsert.isEmpty()) {
                throw new RuntimeException("导入失败：\n" + String.join("\n", errors));
            }
            if (toInsert.isEmpty()) {
                throw new RuntimeException("没有可导入的数据，请在第一张工作表填写后再导入");
            }

            for (Dish dish : toInsert) {
                dishMapper.insert(dish);
                success++;
            }

            Map<String, Object> result = new HashMap<>();
            result.put("success", success);
            result.put("failed", errors.size());
            result.put("errors", errors);
            return result;
        } catch (IOException e) {
            throw new RuntimeException("读取 Excel 失败，请确认文件未损坏后重试");
        } catch (RuntimeException e) {
            String message = e.getMessage();
            if (message != null && (message.startsWith("导入失败")
                    || message.startsWith("单次最多导入")
                    || message.startsWith("没有可导入的数据")
                    || message.startsWith("Excel 文件"))) {
                throw e;
            }
            throw new RuntimeException("Excel 文件格式不正确，请使用「下载模板」的格式重新导入");
        }
    }

    private String getCellString(Cell cell) {
        if (cell == null) return "";
        return switch (cell.getCellType()) {
            case STRING -> cell.getStringCellValue().trim();
            case NUMERIC -> {
                if (DateUtil.isCellDateFormatted(cell)) {
                    yield cell.getDateCellValue().toString();
                }
                double num = cell.getNumericCellValue();
                if (num == Math.floor(num)) {
                    yield String.valueOf((long) num);
                }
                yield String.valueOf(num);
            }
            case BOOLEAN -> String.valueOf(cell.getBooleanCellValue());
            case FORMULA -> cell.getCellFormula();
            default -> "";
        };
    }

    @SneakyThrows
    public void exportDishes(Long shopId, HttpServletResponse response) {
        Shop shop = shopMapper.selectById(shopId);
        String shopName = shop == null ? "店铺" : shop.getName();

        List<Dish> dishes = listDishes(shopId);

        try (Workbook workbook = new XSSFWorkbook()) {
            Sheet sheet = workbook.createSheet("菜品池");

            // 表头
            Row header = sheet.createRow(0);
            String[] titles = {"名称", "价格", "库存", "忌口标签", "图片链接", "上架"};
            for (int i = 0; i < titles.length; i++) {
                Cell cell = header.createCell(i);
                cell.setCellValue(titles[i]);
                CellStyle style = workbook.createCellStyle();
                Font font = workbook.createFont();
                font.setBold(true);
                style.setFont(font);
                cell.setCellStyle(style);
            }

            // 数据行
            for (int i = 0; i < dishes.size(); i++) {
                Dish dish = dishes.get(i);
                Row row = sheet.createRow(i + 1);
                row.createCell(0).setCellValue(dish.getName());
                row.createCell(1).setCellValue(dish.getPrice().doubleValue());
                row.createCell(2).setCellValue(dish.getStock());
                row.createCell(3).setCellValue(parseTagsForExport(dish.getTabooTags()));
                row.createCell(4).setCellValue(dish.getImage() == null ? "" : dish.getImage());
                row.createCell(5).setCellValue(dish.getOnSale() != null && dish.getOnSale() == 1 ? "1" : "0");
            }

            // 自动列宽
            for (int i = 0; i < titles.length; i++) {
                sheet.autoSizeColumn(i);
                int width = sheet.getColumnWidth(i);
                if (width < 3000) sheet.setColumnWidth(i, 3000);
            }

            String fileName = URLEncoder.encode("菜品池_" + shopName + "_" + LocalDate.now().toString().replace("-", "") + ".xlsx", StandardCharsets.UTF_8)
                    .replace("+", "%20");
            response.setContentType("application/vnd.openxmlformats-officedocument.spreadsheetml.sheet");
            response.setHeader("Content-Disposition", "attachment; filename=" + fileName);

            try (OutputStream os = response.getOutputStream()) {
                workbook.write(os);
            }
        }
    }

    private String parseTagsForExport(String tabooTags) {
        try {
            List<String> list = objectMapper.readValue(tabooTags == null ? "[]" : tabooTags, new TypeReference<List<String>>() {});
            return String.join("、", list);
        } catch (Exception e) {
            return "";
        }
    }

    @SneakyThrows
    public void downloadTemplate(HttpServletResponse response) {
        try (Workbook workbook = new XSSFWorkbook()) {
            Sheet sheet = workbook.createSheet("导入模板");
            Row header = sheet.createRow(0);
            String[] titles = {"名称（必填）", "价格（必填）", "库存（必填）", "忌口标签", "图片链接", "上架（1/0）"};
            for (int i = 0; i < titles.length; i++) {
                header.createCell(i).setCellValue(titles[i]);
            }

            // 示例放在第二张工作表，避免用户直接导入模板时把示例菜品写入菜品池
            Sheet exampleSheet = workbook.createSheet("填写示例");
            Row exampleHeader = exampleSheet.createRow(0);
            for (int i = 0; i < titles.length; i++) {
                exampleHeader.createCell(i).setCellValue(titles[i]);
            }
            Row example = exampleSheet.createRow(1);
            example.createCell(0).setCellValue("示例菜品");
            example.createCell(1).setCellValue(18.00);
            example.createCell(2).setCellValue(20);
            example.createCell(3).setCellValue("辣、花生");
            example.createCell(4).setCellValue("https://placehold.co/300x200?text=示例");
            example.createCell(5).setCellValue("1");

            for (int i = 0; i < titles.length; i++) {
                sheet.autoSizeColumn(i);
                int width = sheet.getColumnWidth(i);
                if (width < 3500) sheet.setColumnWidth(i, 3500);
                exampleSheet.autoSizeColumn(i);
                width = exampleSheet.getColumnWidth(i);
                if (width < 3500) exampleSheet.setColumnWidth(i, 3500);
            }

            String fileName = URLEncoder.encode("菜品导入模板.xlsx", StandardCharsets.UTF_8).replace("+", "%20");
            response.setContentType("application/vnd.openxmlformats-officedocument.spreadsheetml.sheet");
            response.setHeader("Content-Disposition", "attachment; filename=" + fileName);

            try (OutputStream os = response.getOutputStream()) {
                workbook.write(os);
            }
        }
    }

    // ========== 盲盒档位 ==========

    public List<BoxTier> listTiers(Long shopId) {
        return boxTierMapper.selectList(new QueryWrapper<BoxTier>()
                .eq("shop_id", shopId)
                .orderByDesc("created_at"));
    }

    public BoxTier getTier(Long shopId, Long tierId) {
        BoxTier tier = boxTierMapper.selectById(tierId);
        if (tier == null || !tier.getShopId().equals(shopId)) {
            throw new RuntimeException("档位不存在");
        }
        return tier;
    }

    @Transactional
    public BoxTier addTier(Long shopId, TierRequest req) {
        validateTierRequest(req, true);
        BoxTier tier = new BoxTier();
        tier.setShopId(shopId);
        tier.setTitle(req.getTitle().trim());
        tier.setPrice(req.getPrice());
        tier.setDishCount(req.getDishCount());
        tier.setDescription(req.getDescription() == null ? "" : req.getDescription().trim());
        tier.setEnabled(req.getEnabled() == null ? 1 : req.getEnabled());
        boxTierMapper.insert(tier);
        return tier;
    }

    @Transactional
    public BoxTier updateTier(Long shopId, Long tierId, TierRequest req) {
        validateTierRequest(req, false);
        BoxTier tier = getTier(shopId, tierId);
        UpdateWrapper<BoxTier> wrapper = new UpdateWrapper<BoxTier>()
                .eq("id", tierId)
                .eq("shop_id", shopId);
        boolean changed = false;
        if (req.getTitle() != null) {
            wrapper.set("title", req.getTitle().trim());
            changed = true;
        }
        if (req.getPrice() != null) {
            wrapper.set("price", req.getPrice());
            changed = true;
        }
        if (req.getDishCount() != null) {
            wrapper.set("dish_count", req.getDishCount());
            changed = true;
        }
        if (req.getDescription() != null) {
            wrapper.set("description", req.getDescription().trim());
            changed = true;
        }
        if (req.getEnabled() != null) {
            wrapper.set("enabled", req.getEnabled());
            changed = true;
        }
        if (changed) {
            boxTierMapper.update(null, wrapper);
            tier = getTier(shopId, tierId);
        }
        return tier;
    }

    @Transactional
    public void deleteTier(Long shopId, Long tierId) {
        getTier(shopId, tierId);
        Long orderCount = ordersMapper.selectCount(new QueryWrapper<Orders>().eq("tier_id", tierId));
        if (orderCount != null && orderCount > 0) {
            throw new RuntimeException("该档位已有 " + orderCount + " 笔订单，不能删除，请改为下架");
        }
        boxTierMapper.deleteById(tierId);
    }

    private void validateTierRequest(TierRequest req, boolean create) {
        if (create || req.getTitle() != null) {
            if (req.getTitle() == null || req.getTitle().trim().isEmpty()) {
                throw new RuntimeException("档位名称不能为空");
            }
            if (req.getTitle().trim().length() > 100) {
                throw new RuntimeException("档位名称不能超过 100 个字符");
            }
        }
        if (create || req.getPrice() != null) {
            if (req.getPrice() == null || req.getPrice().compareTo(BigDecimal.ZERO) < 0
                    || req.getPrice().compareTo(new BigDecimal("99999999.99")) > 0) {
                throw new RuntimeException("价格需在 0 ~ 99999999.99 之间");
            }
        }
        if (create || req.getDishCount() != null) {
            if (req.getDishCount() == null || req.getDishCount() < 1 || req.getDishCount() > 10) {
                throw new RuntimeException("每盒道数需在 1 ~ 10 之间");
            }
        }
        if (req.getDescription() != null && req.getDescription().trim().length() > 500) {
            throw new RuntimeException("档位描述不能超过 500 个字符");
        }
    }

    // ========== 订单管理 ==========

    @SneakyThrows
    public List<Map<String, Object>> listOrders(Long shopId, String status) {
        QueryWrapper<Orders> wrapper = new QueryWrapper<Orders>().eq("shop_id", shopId);
        if (status != null && !status.isBlank()) {
            wrapper.eq("status", status);
        }
        wrapper.orderByDesc("created_at");
        List<Orders> orders = ordersMapper.selectList(wrapper);

        List<Map<String, Object>> result = new ArrayList<>();
        for (Orders order : orders) {
            Map<String, Object> map = new HashMap<>();
            map.put("id", order.getId());
            map.put("orderNo", order.getOrderNo());
            map.put("status", order.getStatus());
            map.put("totalPrice", order.getTotalPrice());
            // 取餐码不返回给商家：核销时由顾客出示取餐码、商家输入校验，保证核销凭证只在顾客手中
            map.put("createdAt", order.getCreatedAt());
            map.put("paidAt", order.getPaidAt());
            map.put("revealedAt", order.getRevealedAt());
            map.put("doneAt", order.getDoneAt());
            map.put("cancelledAt", order.getCancelledAt());
            map.put("cancelRequestAt", order.getCancelRequestAt());
            map.put("cancelSide", order.getCancelSide());
            map.put("liability", order.getLiability());
            map.put("refundAmount", order.getRefundAmount());
            map.put("compensation", order.getCompensation());
            map.put("cancelReason", order.getCancelReason());
            map.put("taboos", objectMapper.readValue(order.getTaboos() == null ? "[]" : order.getTaboos(), new TypeReference<List<String>>() {}));

            User customer = userMapper.selectById(order.getUserId());
            map.put("customer", customer == null ? "" : customer.getNickname());

            BoxTier tier = boxTierMapper.selectById(order.getTierId());
            map.put("tier", tier == null ? "" : tier.getTitle());
            int dishCount = order.getTierDishCount() != null
                    ? order.getTierDishCount()
                    : (tier == null ? 1 : tier.getDishCount());
            map.put("tierDishCount", dishCount);
            // 盲盒保密：仅 revealed/done 返回具体菜品，备餐及之前只给道数
            boolean opened = OrderService.REVEALED.equals(order.getStatus()) || OrderService.DONE.equals(order.getStatus());
            map.put("dishes", opened
                    ? objectMapper.readValue(order.getDishes() == null ? "[]" : order.getDishes(), new TypeReference<List<Map<String, Object>>>() {})
                    : Collections.emptyList());
            result.add(map);
        }
        return result;
    }

    @SneakyThrows
    @Transactional
    public Map<String, Object> verify(Long shopId, VerifyRequest req) {
        String code = req.getPickupCode();
        if (code == null || code.length() != 6) {
            throw new RuntimeException("取餐码为 6 位数字");
        }
        // 只核销「待取餐」订单并加行锁；历史订单可能跨天存在同码，取最新一笔
        Orders order = ordersMapper.selectOne(new QueryWrapper<Orders>()
                .eq("shop_id", shopId)
                .eq("pickup_code", code)
                .eq("status", OrderService.REVEALED)
                .orderByDesc("paid_at")
                .last("LIMIT 1 FOR UPDATE"));
        if (order == null) {
            Orders any = ordersMapper.selectOne(new QueryWrapper<Orders>()
                    .eq("shop_id", shopId)
                    .eq("pickup_code", code)
                    .orderByDesc("paid_at")
                    .last("LIMIT 1"));
            if (any == null) {
                throw new RuntimeException("取餐码不存在或不是本店订单");
            }
            if (OrderService.DONE.equals(any.getStatus())) {
                throw new RuntimeException("该订单已核销");
            }
            throw new RuntimeException("订单状态不允许核销");
        }

        order.setStatus(OrderService.DONE);
        order.setDoneAt(LocalDateTime.now());
        ordersMapper.updateById(order);

        Map<String, Object> map = new HashMap<>();
        map.put("id", order.getId());
        map.put("orderNo", order.getOrderNo());
        map.put("totalPrice", order.getTotalPrice());
        map.put("status", order.getStatus());
        map.put("dishes", objectMapper.readValue(order.getDishes() == null ? "[]" : order.getDishes(), new TypeReference<List<Map<String, Object>>>() {}));
        return map;
    }

    // ========== 营业统计 ==========

    @SneakyThrows
    public Map<String, Object> stats(Long shopId) {
        LocalDate today = LocalDate.now();
        LocalDateTime startOfDay = today.atStartOfDay();
        LocalDateTime endOfDay = today.plusDays(1).atStartOfDay();
        List<String> paidStates = OrderService.PAID_STATES; // to_accept/preparing/cancel_pending/revealed/done

        // 今日订单（created_at 在今天，涉及金额的状态）
        List<Orders> todayOrders = ordersMapper.selectList(new QueryWrapper<Orders>()
                .eq("shop_id", shopId)
                .ge("created_at", startOfDay)
                .lt("created_at", endOfDay)
                .in("status", paidStates));

        int todayOrderCount = todayOrders.size();
        BigDecimal todayRevenue = todayOrders.stream()
                .map(Orders::getTotalPrice)
                .reduce(BigDecimal.ZERO, BigDecimal::add);

        // 累计订单
        Long totalOrderCount = ordersMapper.selectCount(new QueryWrapper<Orders>()
                .eq("shop_id", shopId)
                .in("status", paidStates));

        // 评价均分
        List<Review> reviews = reviewMapper.selectList(new QueryWrapper<Review>().eq("shop_id", shopId));
        double avgRating = 0.0;
        if (!reviews.isEmpty()) {
            int sum = reviews.stream().mapToInt(Review::getRating).sum();
            avgRating = BigDecimal.valueOf(sum)
                    .divide(BigDecimal.valueOf(reviews.size()), 2, RoundingMode.HALF_UP)
                    .doubleValue();
        }

        // 各档位销量
        List<BoxTier> tiers = boxTierMapper.selectList(new QueryWrapper<BoxTier>().eq("shop_id", shopId));
        List<Map<String, Object>> tierStats = new ArrayList<>();
        for (BoxTier tier : tiers) {
            Long count = ordersMapper.selectCount(new QueryWrapper<Orders>()
                    .eq("shop_id", shopId)
                    .eq("tier_id", tier.getId())
                    .in("status", paidStates));
            Map<String, Object> m = new HashMap<>();
            m.put("title", tier.getTitle());
            m.put("count", count);
            tierStats.add(m);
        }

        // 风控与接单统计：今日创建、且被商家主动取消的订单（与接单率分子同一口径）
        Long merchantCancelToday = ordersMapper.selectCount(new QueryWrapper<Orders>()
                .eq("shop_id", shopId)
                .eq("status", OrderService.CANCELLED)
                .eq("cancel_side", "merchant")
                .ge("created_at", startOfDay)
                .lt("created_at", endOfDay));
        // 接单率（今日）：进入备餐及之后 = 已接单；拒单/主动取消 = 商家侧取消
        Long acceptedToday = ordersMapper.selectCount(new QueryWrapper<Orders>()
                .eq("shop_id", shopId)
                .ge("created_at", startOfDay)
                .in("status", Arrays.asList(OrderService.PREPARING, OrderService.CANCEL_PENDING,
                        OrderService.REVEALED, OrderService.DONE)));
        long accepted = acceptedToday == null ? 0 : acceptedToday;
        long cancelled = merchantCancelToday == null ? 0 : merchantCancelToday;
        int acceptRate = (int) Math.round(accepted + cancelled == 0 ? 100.0 : accepted * 100.0 / (accepted + cancelled));

        Map<String, Object> result = new HashMap<>();
        result.put("todayOrderCount", todayOrderCount);
        result.put("todayRevenue", todayRevenue);
        result.put("totalOrderCount", totalOrderCount);
        result.put("avgRating", avgRating);
        result.put("tierStats", tierStats);
        result.put("merchantCancelToday", cancelled);
        result.put("acceptRate", acceptRate);
        result.put("merchantCancelLimit", OrderService.MERCHANT_DAILY_CANCEL_LIMIT);
        return result;
    }
}
