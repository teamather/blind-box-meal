package com.example.blindbox.config;

import com.baomidou.mybatisplus.core.conditions.query.QueryWrapper;
import com.example.blindbox.common.Result;
import com.example.blindbox.common.UserContext;
import com.example.blindbox.entity.Token;
import com.example.blindbox.entity.User;
import com.example.blindbox.mapper.TokenMapper;
import com.example.blindbox.mapper.UserMapper;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.HandlerInterceptor;

import java.io.IOException;
import java.time.LocalDateTime;

@Component
@RequiredArgsConstructor
public class AuthInterceptor implements HandlerInterceptor {

    private final TokenMapper tokenMapper;
    private final UserMapper userMapper;
    private final ObjectMapper objectMapper = new ObjectMapper();

    @Override
    public boolean preHandle(HttpServletRequest request, HttpServletResponse response, Object handler) throws Exception {
        // 放行 OPTIONS 预检请求
        if ("OPTIONS".equalsIgnoreCase(request.getMethod())) {
            return true;
        }

        String authHeader = request.getHeader("Authorization");
        if (authHeader == null || !authHeader.startsWith("Bearer ")) {
            writeError(response, "请先登录");
            return false;
        }

        String tokenValue = authHeader.substring(7);
        Token token = tokenMapper.selectOne(new QueryWrapper<Token>().eq("token", tokenValue));
        if (token == null) {
            writeError(response, "登录已失效，请重新登录");
            return false;
        }
        if (token.getCreatedAt() != null && token.getCreatedAt().isBefore(LocalDateTime.now().minusDays(7))) {
            tokenMapper.delete(new QueryWrapper<Token>().eq("token", token.getToken()));
            writeError(response, "登录已过期，请重新登录");
            return false;
        }

        User user = userMapper.selectById(token.getUserId());
        if (user == null) {
            writeError(response, "用户不存在");
            return false;
        }
        if (user.getStatus() != null && user.getStatus() == 0) {
            writeError(response, "账号已被禁用，请联系管理员");
            return false;
        }

        UserContext.set(user);
        return true;
    }

    @Override
    public void afterCompletion(HttpServletRequest request, HttpServletResponse response, Object handler, Exception ex) throws Exception {
        UserContext.clear();
    }

    private void writeError(HttpServletResponse response, String msg) throws IOException {
        response.setContentType("application/json;charset=UTF-8");
        response.setStatus(HttpServletResponse.SC_UNAUTHORIZED);
        response.getWriter().write(objectMapper.writeValueAsString(Result.fail(msg)));
    }
}
