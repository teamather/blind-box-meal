package com.example.blindbox.entity;

import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

@Data
@TableName("token")
public class Token {
    private String token;
    private Long userId;
    private LocalDateTime createdAt;
}
