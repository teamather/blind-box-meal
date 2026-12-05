package com.example.blindbox.service;

import com.baomidou.mybatisplus.core.conditions.query.QueryWrapper;
import com.example.blindbox.entity.*;
import com.example.blindbox.mapper.*;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.RequiredArgsConstructor;
import lombok.SneakyThrows;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.*;

@Service
@RequiredArgsConstructor
public class ShopService {

    private final ShopMapper shopMapper;
    private final BoxTierMapper boxTierMapper;
    private final DishMapper dishMapper;
    private final ReviewMapper reviewMapper;
    private final UserMapper userMapper;
    private final ObjectMapper objectMapper = new ObjectMapper();

    @SneakyThrows
    public List<Map<String, Object>> listShops() {
        List<Shop> shops = shopMapper.selectList(null);
        List<Map<String, Object>> result = new ArrayList<>();
        for (Shop shop : shops) {
            User owner = userMapper.selectById(shop.getUserId());
            // 商家账号被禁用时，店铺对顾客不可见
            if (owner == null || (owner.getStatus() != null && owner.getStatus() == 0)) {
                continue;
            }
            Map<String, Object> map = new HashMap<>();
            map.put("id", shop.getId());
            map.put("name", shop.getName());
            map.put("address", shop.getAddress());
            map.put("notice", shop.getNotice());

            List<BoxTier> tiers = boxTierMapper.selectList(new QueryWrapper<BoxTier>()
                    .eq("shop_id", shop.getId())
                    .eq("enabled", 1));
            map.put("tiers", tiers);

            // 平均评分
            List<Review> reviews = reviewMapper.selectList(new QueryWrapper<Review>().eq("shop_id", shop.getId()));
            double avg = 0.0;
            if (!reviews.isEmpty()) {
                int sum = reviews.stream().mapToInt(Review::getRating).sum();
                avg = BigDecimal.valueOf(sum)
                        .divide(BigDecimal.valueOf(reviews.size()), 1, RoundingMode.HALF_UP)
                        .doubleValue();
            }
            map.put("avgRating", avg);
            result.add(map);
        }
        return result;
    }

    @SneakyThrows
    public Map<String, Object> getShopDetail(Long shopId) {
        Shop shop = shopMapper.selectById(shopId);
        if (shop == null) {
            throw new RuntimeException("店铺不存在");
        }
        User owner = userMapper.selectById(shop.getUserId());
        if (owner == null || (owner.getStatus() != null && owner.getStatus() == 0)) {
            throw new RuntimeException("店铺已停业");
        }

        Map<String, Object> result = new HashMap<>();
        result.put("id", shop.getId());
        result.put("name", shop.getName());
        result.put("address", shop.getAddress());
        result.put("notice", shop.getNotice());

        List<BoxTier> tiers = boxTierMapper.selectList(new QueryWrapper<BoxTier>()
                .eq("shop_id", shop.getId())
                .eq("enabled", 1)
                .orderByAsc("price"));
        result.put("tiers", tiers);

        List<Dish> dishes = dishMapper.selectList(new QueryWrapper<Dish>()
                .eq("shop_id", shop.getId())
                .eq("on_sale", 1)
                .orderByDesc("created_at"));
        // 解析忌口标签
        List<Map<String, Object>> dishList = new ArrayList<>();
        for (Dish dish : dishes) {
            Map<String, Object> m = new HashMap<>();
            m.put("id", dish.getId());
            m.put("name", dish.getName());
            m.put("price", dish.getPrice());
            m.put("image", dish.getImage());
            m.put("stock", dish.getStock());
            m.put("tabooTags", objectMapper.readValue(dish.getTabooTags() == null ? "[]" : dish.getTabooTags(), new TypeReference<List<String>>() {}));
            dishList.add(m);
        }
        result.put("dishes", dishList);

        List<Review> reviews = reviewMapper.selectList(new QueryWrapper<Review>()
                .eq("shop_id", shop.getId())
                .orderByDesc("created_at"));
        List<Map<String, Object>> reviewList = new ArrayList<>();
        for (Review review : reviews) {
            Map<String, Object> m = new HashMap<>();
            m.put("id", review.getId());
            m.put("rating", review.getRating());
            m.put("content", review.getContent());
            m.put("images", objectMapper.readValue(review.getImages() == null ? "[]" : review.getImages(), new TypeReference<List<String>>() {}));
            m.put("createdAt", review.getCreatedAt());
            User user = userMapper.selectById(review.getUserId());
            m.put("nickname", user == null ? "" : user.getNickname());
            reviewList.add(m);
        }
        result.put("reviews", reviewList);

        // 平均评分
        double avg = 0.0;
        if (!reviews.isEmpty()) {
            int sum = reviews.stream().mapToInt(Review::getRating).sum();
            avg = BigDecimal.valueOf(sum)
                    .divide(BigDecimal.valueOf(reviews.size()), 1, RoundingMode.HALF_UP)
                    .doubleValue();
        }
        result.put("avgRating", avg);

        return result;
    }
}
