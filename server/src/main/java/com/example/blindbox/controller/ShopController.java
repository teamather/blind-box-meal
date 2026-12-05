package com.example.blindbox.controller;

import com.example.blindbox.common.Result;
import com.example.blindbox.service.ShopService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/shops")
@RequiredArgsConstructor
public class ShopController {

    private final ShopService shopService;

    @GetMapping
    public Result<List<Map<String, Object>>> listShops() {
        return Result.ok(shopService.listShops());
    }

    @GetMapping("/{id}")
    public Result<Map<String, Object>> getShopDetail(@PathVariable Long id) {
        return Result.ok(shopService.getShopDetail(id));
    }
}
