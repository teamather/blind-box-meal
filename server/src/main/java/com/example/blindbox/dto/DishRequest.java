package com.example.blindbox.dto;

import lombok.Data;

import java.math.BigDecimal;
import java.util.List;

@Data
public class DishRequest {
    private String name;
    private BigDecimal price;
    private String image;
    private Integer stock;
    private List<String> tabooTags;
    private Integer onSale;
}
