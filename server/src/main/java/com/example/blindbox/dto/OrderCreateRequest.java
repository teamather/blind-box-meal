package com.example.blindbox.dto;

import com.fasterxml.jackson.annotation.JsonAlias;
import lombok.Data;

import java.math.BigDecimal;
import java.util.List;

/**
 * 创建订单请求。接口字段为 {shop_id, tier_id, taboos}，
 * 通过 @JsonAlias 同时兼容 snake_case 与 camelCase。
 */
@Data
public class OrderCreateRequest {
    @JsonAlias("shop_id")
    private Long shopId;
    @JsonAlias("tier_id")
    private Long tierId;
    private List<String> taboos;
    /** 前端下单页展示的价格/道数，用于发现商家在浏览期间改价改配置 */
    @JsonAlias("expected_price")
    private BigDecimal expectedPrice;
    @JsonAlias("expected_dish_count")
    private Integer expectedDishCount;
}
