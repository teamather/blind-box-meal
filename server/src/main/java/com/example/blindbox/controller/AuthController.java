package com.example.blindbox.controller;

import com.example.blindbox.common.Result;
import com.example.blindbox.common.UserContext;
import com.example.blindbox.dto.LoginRequest;
import com.example.blindbox.dto.RegisterRequest;
import com.example.blindbox.entity.User;
import com.example.blindbox.service.AuthService;
import jakarta.servlet.http.HttpServletRequest;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

@RestController
@RequestMapping("/api/auth")
@RequiredArgsConstructor
public class AuthController {

    private final AuthService authService;

    @PostMapping("/register")
    public Result<User> register(@RequestBody RegisterRequest req, HttpServletRequest request) {
        return Result.ok(authService.register(req, request.getRemoteAddr()));
    }

    @PostMapping("/login")
    public Result<Map<String, Object>> login(@RequestBody LoginRequest req, HttpServletRequest request) {
        return Result.ok(authService.login(req, request.getRemoteAddr()));
    }

    @GetMapping("/profile")
    public Result<User> profile() {
        return Result.ok(UserContext.get());
    }

    /** 退出登录：删除当前 token，旧 token 立即失效 */
    @PostMapping("/logout")
    public Result<?> logout(HttpServletRequest request) {
        String header = request.getHeader("Authorization");
        if (header != null && header.startsWith("Bearer ")) {
            authService.logout(header.substring(7));
        }
        return Result.ok();
    }
}
