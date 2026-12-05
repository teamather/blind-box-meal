package com.example.blindbox.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

@Data
@TableName("admin_log")
public class AdminLog {
    @TableId(type = IdType.AUTO)
    private Long id;
    private Long adminId;
    private String username;
    /** FORCE_CANCEL / AFTER_SALE_APPROVE / AFTER_SALE_REJECT */
    private String action;
    private Long orderId;
    private String detail;
    private LocalDateTime createdAt;
}
