package com.example.blindbox.dto;

import lombok.Data;

/**
 * 管理员创建/编辑用户请求。
 * role: customer / merchant / admin；创建商家或把账号改为商家时需传 shopName。
 */
@Data
public class AdminUserRequest {
    /** 创建时必填 */
    private String username;
    /** 创建时必填；编辑时传则重置密码 */
    private String password;
    private String nickname;
    /** customer / merchant / admin */
    private String role;
    /** 1 正常 0 禁用 */
    private Integer status;
    /** 商家店铺名（角色为 merchant 时必填） */
    private String shopName;
    private String shopAddress;
}
