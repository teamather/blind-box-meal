package com.example.blindbox.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

@Data
@TableName("box_tier")
public class BoxTier {
    @TableId(type = IdType.AUTO)
    private Long id;
    private Long shopId;
    private String title;
    private BigDecimal price;
    private Integer dishCount;
    private String description;
    private Integer enabled;
    private LocalDateTime createdAt;
}
