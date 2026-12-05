package com.example.blindbox.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Data
@TableName("dish")
public class Dish {
    @TableId(type = IdType.AUTO)
    private Long id;
    private Long shopId;
    private String name;
    private BigDecimal price;
    private String image;
    private Integer stock;
    // JSON 数组字符串，如 ["辣","花生"]
    private String tabooTags;
    private Integer onSale;
    private LocalDateTime createdAt;
}
