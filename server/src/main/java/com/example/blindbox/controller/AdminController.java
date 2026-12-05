package com.example.blindbox.controller;

import com.example.blindbox.common.Result;
import com.example.blindbox.common.UserContext;
import com.example.blindbox.dto.AdminUserRequest;
import com.example.blindbox.service.AdminService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

/**
 * 管理员接口：创建并管理各类角色（customer / merchant / admin）。
 * 仅 role=admin 可访问。
 */
@RestController
@RequestMapping("/api/admin")
@RequiredArgsConstructor
public class AdminController {

    private final AdminService adminService;

    private void checkAdmin() {
        if (!"admin".equals(UserContext.get().getRole())) {
            throw new RuntimeException("无权限访问管理员接口");
        }
    }

    @GetMapping("/users")
    public Result<List<Map<String, Object>>> listUsers(
            @RequestParam(required = false) String role,
            @RequestParam(required = false) String keyword) {
        checkAdmin();
        return Result.ok(adminService.listUsers(role, keyword));
    }

    @PostMapping("/users")
    public Result<Map<String, Object>> createUser(@RequestBody AdminUserRequest req) {
        checkAdmin();
        return Result.ok(adminService.createUser(req));
    }

    @PutMapping("/users/{id}")
    public Result<Map<String, Object>> updateUser(@PathVariable Long id, @RequestBody AdminUserRequest req) {
        checkAdmin();
        return Result.ok(adminService.updateUser(id, req));
    }

    @DeleteMapping("/users/{id}")
    public Result<?> deleteUser(@PathVariable Long id) {
        checkAdmin();
        adminService.deleteUser(id);
        return Result.ok();
    }
}
