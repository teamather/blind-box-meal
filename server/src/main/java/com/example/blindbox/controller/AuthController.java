package com.example.blindbox.controller;

import com.example.blindbox.common.Result;
import com.example.blindbox.common.UserContext;
import com.example.blindbox.dto.LoginRequest;
import com.example.blindbox.dto.RegisterRequest;
import com.example.blindbox.entity.User;
import com.example.blindbox.service.AuthService;
import jakarta.servlet.http.HttpServletRequest;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

@RestController
@RequestMapping("/api/auth")
@RequiredArgsConstructor
public class AuthController {

    private final AuthService authService;

    /** 可信代理地址，逗号分隔；支持精确 IP 或 192.168. 这类前缀（以 * 结尾）。为空时一律使用 remoteAddr */
    @Value("${app.trusted-proxies:}")
    private String trustedProxies;

    @PostMapping("/register")
    public Result<User> register(@RequestBody RegisterRequest req, HttpServletRequest request) {
        return Result.ok(authService.register(req, resolveClientIp(request)));
    }

    @PostMapping("/login")
    public Result<Map<String, Object>> login(@RequestBody LoginRequest req, HttpServletRequest request) {
        return Result.ok(authService.login(req, resolveClientIp(request)));
    }

    private String resolveClientIp(HttpServletRequest request) {
        String remote = request.getRemoteAddr();
        if (remote == null || !isTrustedProxy(remote)) {
            return remote == null ? "" : remote;
        }
        String forwarded = request.getHeader("X-Forwarded-For");
        if (forwarded == null || forwarded.isBlank()) {
            return remote;
        }
        String first = forwarded.split(",")[0].trim();
        return first.isEmpty() ? remote : first;
    }

    private boolean isTrustedProxy(String ip) {
        if (trustedProxies == null || trustedProxies.isBlank()) {
            return false;
        }
        for (String item : trustedProxies.split(",")) {
            String rule = item.trim();
            if (rule.isEmpty()) {
                continue;
            }
            if (rule.endsWith("*")) {
                if (ip.startsWith(rule.substring(0, rule.length() - 1))) {
                    return true;
                }
            } else if (rule.equals(ip)) {
                return true;
            }
        }
        return false;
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
