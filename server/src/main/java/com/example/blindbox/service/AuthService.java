package com.example.blindbox.service;

import com.baomidou.mybatisplus.core.conditions.query.QueryWrapper;
import com.example.blindbox.common.LoginAttemptLimiter;
import com.example.blindbox.dto.LoginRequest;
import com.example.blindbox.dto.RegisterRequest;
import com.example.blindbox.entity.Token;
import com.example.blindbox.entity.User;
import com.example.blindbox.mapper.TokenMapper;
import com.example.blindbox.mapper.UserMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class AuthService {

    private final UserMapper userMapper;
    private final TokenMapper tokenMapper;
    private final LoginAttemptLimiter loginAttemptLimiter;

    @Transactional
    public User register(RegisterRequest req, String clientIp) {
        String registerKey = "register|" + (clientIp == null ? "" : clientIp);
        if (loginAttemptLimiter.isBlocked(registerKey)) {
            throw new RuntimeException("注册过于频繁，请 1 分钟后再试");
        }
        if (req.getUsername() == null || req.getUsername().isBlank()) {
            throw fail(registerKey, "用户名不能为空");
        }
        if (req.getPassword() == null || req.getPassword().isBlank()) {
            throw fail(registerKey, "密码不能为空");
        }
        String username = req.getUsername().trim();
        if (username.length() > 50) {
            throw fail(registerKey, "用户名不能超过 50 个字符");
        }
        if (req.getPassword().length() > 100) {
            throw fail(registerKey, "密码不能超过 100 个字符");
        }
        String nickname = req.getNickname() == null ? "" : req.getNickname().trim();
        if (nickname.length() > 50) {
            throw fail(registerKey, "昵称不能超过 50 个字符");
        }
        // 查重前先 trim，避免「test 」绕过唯一性校验后与「test」冲突
        Long count = userMapper.selectCount(new QueryWrapper<User>().eq("username", username));
        if (count > 0) {
            throw fail(registerKey, "用户名已存在");
        }
        User user = new User();
        user.setUsername(username);
        // 课设允许明文存储，生产环境必须加盐哈希
        user.setPassword(req.getPassword());
        user.setNickname(nickname);
        user.setRole("customer");
        user.setStatus(1);
        userMapper.insert(user);
        loginAttemptLimiter.reset(registerKey);
        return user;
    }

    private RuntimeException fail(String key, String message) {
        loginAttemptLimiter.recordFailure(key);
        return new RuntimeException(message);
    }

    @Transactional
    public Map<String, Object> login(LoginRequest req, String clientIp) {
        if (req.getUsername() == null || req.getPassword() == null) {
            throw new RuntimeException("用户名或密码不能为空");
        }
        String username = req.getUsername().trim();
        // 数据库用户名大小写不敏感，限流 key 也统一小写，防止 Test/TEST 绕过失败次数限制
        String attemptKey = (clientIp == null ? "" : clientIp) + "|" + username.toLowerCase(Locale.ROOT);
        if (loginAttemptLimiter.isBlocked(attemptKey)) {
            throw new RuntimeException("登录尝试过于频繁，请 1 分钟后再试");
        }
        User user = userMapper.selectOne(new QueryWrapper<User>()
                .eq("username", username));
        if (user == null) {
            loginAttemptLimiter.recordFailure(attemptKey);
            throw new RuntimeException("用户名或密码错误");
        }
        if (!user.getPassword().equals(req.getPassword())) {
            loginAttemptLimiter.recordFailure(attemptKey);
            throw new RuntimeException("用户名或密码错误");
        }
        if (user.getStatus() != null && user.getStatus() == 0) {
            throw new RuntimeException("账号已被禁用，请联系管理员");
        }
        // 锁定用户行并二次校验，避免与改密/禁用/并发登录竞态；同时保证 token 上限严格生效
        user = userMapper.selectOne(new QueryWrapper<User>().eq("id", user.getId()).last("FOR UPDATE"));
        if (user == null) {
            throw new RuntimeException("用户名或密码错误");
        }
        if (user.getStatus() != null && user.getStatus() == 0) {
            throw new RuntimeException("账号已被禁用，请联系管理员");
        }
        if (!user.getPassword().equals(req.getPassword())) {
            loginAttemptLimiter.recordFailure(attemptKey);
            throw new RuntimeException("用户名或密码错误");
        }
        loginAttemptLimiter.reset(attemptKey);

        // 清理过期 token，避免 token 表无限增长
        tokenMapper.delete(new QueryWrapper<Token>()
                .eq("user_id", user.getId())
                .lt("created_at", LocalDateTime.now().minusDays(7)));
        // 单账号最多保留 20 个有效登录 token，避免反复登录无限堆积
        // 使用 FOR UPDATE 当前读，避免 REPEATABLE READ 快照导致并发登录漏算
        List<Token> existingTokens = tokenMapper.selectList(new QueryWrapper<Token>()
                .eq("user_id", user.getId())
                .orderByDesc("created_at")
                .last("FOR UPDATE"));
        if (existingTokens.size() >= 20) {
            for (Token old : existingTokens.subList(19, existingTokens.size())) {
                tokenMapper.delete(new QueryWrapper<Token>().eq("token", old.getToken()));
            }
        }

        String tokenValue = UUID.randomUUID().toString().replace("-", "");
        Token token = new Token();
        token.setToken(tokenValue);
        token.setUserId(user.getId());
        token.setCreatedAt(LocalDateTime.now());
        tokenMapper.insert(token);

        Map<String, Object> result = new HashMap<>();
        result.put("token", tokenValue);
        result.put("user", user);
        return result;
    }

    /** 退出登录：使当前 token 立即失效 */
    public void logout(String tokenValue) {
        if (tokenValue != null && !tokenValue.isBlank()) {
            tokenMapper.delete(new QueryWrapper<Token>().eq("token", tokenValue));
        }
    }
}
