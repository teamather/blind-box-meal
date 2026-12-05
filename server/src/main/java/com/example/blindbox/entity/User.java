package com.example.blindbox.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import com.fasterxml.jackson.annotation.JsonIgnore;
import lombok.Data;

import java.time.LocalDateTime;

@Data
@TableName("user")
public class User {
    @TableId(type = IdType.AUTO)
    private Long id;
    private String username;
    // 课设允许明文存储，生产环境必须加盐哈希；不随接口返回给前端
    @JsonIgnore
    private String password;
    private String nickname;
    private String role;
    // 1 正常 0 禁用（禁用后无法登录，由管理员维护）
    private Integer status;
    private LocalDateTime createdAt;
}
