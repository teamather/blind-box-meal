package com.example.blindbox.service;

import com.baomidou.mybatisplus.core.conditions.query.QueryWrapper;
import com.example.blindbox.common.UserContext;
import com.example.blindbox.dto.AdminUserRequest;
import com.example.blindbox.entity.Shop;
import com.example.blindbox.entity.User;
import com.example.blindbox.mapper.*;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.*;

/**
 * 管理员服务：创建并管理各类角色（customer / merchant / admin）账号。
 * 保护规则：
 *  - 不能删除/禁用/改角色 自己；
 *  - 系统至少保留一名可用管理员；
 *  - 绑定店铺的商家账号不允许删除或改成其它角色（可用禁用代替）；
 *  - 存在订单/评价等业务数据的账号不允许物理删除（可用禁用代替）。
 */
@Service
@RequiredArgsConstructor
public class AdminService {

    private final UserMapper userMapper;
    private final TokenMapper tokenMapper;
    private final ShopMapper shopMapper;
    private final OrdersMapper ordersMapper;
    private final ReviewMapper reviewMapper;

    private static final Set<String> ROLES = new HashSet<>(Arrays.asList("customer", "merchant", "admin"));

    // ========== 查询 ==========

    public List<Map<String, Object>> listUsers(String role, String keyword) {
        QueryWrapper<User> wrapper = new QueryWrapper<>();
        if (role != null && !role.isBlank()) {
            wrapper.eq("role", role);
        }
        if (keyword != null && !keyword.isBlank()) {
            wrapper.and(w -> w.like("username", keyword).or().like("nickname", keyword));
        }
        wrapper.orderByAsc("id");
        List<User> users = userMapper.selectList(wrapper);

        List<Map<String, Object>> result = new ArrayList<>();
        for (User user : users) {
            result.add(toUserMap(user));
        }
        return result;
    }

    private Map<String, Object> toUserMap(User user) {
        Map<String, Object> map = new HashMap<>();
        map.put("id", user.getId());
        map.put("username", user.getUsername());
        map.put("nickname", user.getNickname());
        map.put("role", user.getRole());
        map.put("status", user.getStatus());
        map.put("createdAt", user.getCreatedAt());
        // 商家附带其店铺信息
        Shop shop = shopMapper.selectOne(new QueryWrapper<Shop>().eq("user_id", user.getId()));
        map.put("shop", shop == null ? null : shop.getName());
        map.put("shopAddress", shop == null ? null : shop.getAddress());
        return map;
    }

    // ========== 创建 ==========

    @Transactional
    public Map<String, Object> createUser(AdminUserRequest req) {
        validateBase(req);
        validateFieldLengths(req, true);
        String username = req.getUsername().trim();
        if (userMapper.selectCount(new QueryWrapper<User>().eq("username", username)) > 0) {
            throw new RuntimeException("用户名已存在");
        }
        if ("merchant".equals(req.getRole()) && isBlank(req.getShopName())) {
            throw new RuntimeException("创建商家账号必须填写店铺名称");
        }

        User user = new User();
        user.setUsername(username);
        user.setPassword(req.getPassword());
        user.setNickname(req.getNickname() == null ? "" : req.getNickname().trim());
        user.setRole(req.getRole());
        user.setStatus(req.getStatus() == null ? 1 : (req.getStatus() == 0 ? 0 : 1));
        // created_at 由数据库 DEFAULT CURRENT_TIMESTAMP 填充
        userMapper.insert(user);

        if ("merchant".equals(req.getRole())) {
            createShop(user.getId(), req);
        }
        return toUserMap(userMapper.selectById(user.getId()));
    }

    private void createShop(Long userId, AdminUserRequest req) {
        Shop shop = new Shop();
        shop.setUserId(userId);
        shop.setName(req.getShopName().trim());
        shop.setAddress(req.getShopAddress() == null ? "" : req.getShopAddress().trim());
        shop.setNotice("");
        shopMapper.insert(shop);
    }

    // ========== 编辑 ==========

    @Transactional
    public Map<String, Object> updateUser(Long id, AdminUserRequest req) {
        validateFieldLengths(req, false);
        // 锁定目标用户行，统一“用户→token”锁顺序，避免与登录/改密并发死锁
        User target = userMapper.selectOne(new QueryWrapper<User>().eq("id", id).last("FOR UPDATE"));
        if (target == null) {
            throw new RuntimeException("用户不存在");
        }
        Long me = UserContext.get().getId();
        boolean self = me.equals(id);

        String newRole = req.getRole() != null ? req.getRole() : target.getRole();
        if (!ROLES.contains(newRole)) {
            throw new RuntimeException("角色不合法");
        }
        boolean roleChanged = !newRole.equals(target.getRole());

        // 自我保护
        if (self && (roleChanged || (req.getStatus() != null && req.getStatus() == 0))) {
            throw new RuntimeException("不能修改自己的角色或禁用自己");
        }

        // 商家绑店约束：离开商家角色或物理删除前需先处理店铺
        if (roleChanged && "merchant".equals(target.getRole()) && hasShop(id)) {
            throw new RuntimeException("该账号已绑定店铺，不能直接变更角色（可改为禁用该账号）");
        }
        if (roleChanged && "merchant".equals(newRole) && isBlank(req.getShopName())) {
            throw new RuntimeException("改为商家角色必须填写店铺名称");
        }

        // 管理员保底：降级/禁用前须至少剩一名可用管理员
        if (isOrBecomesAdmin(target.getRole(), newRole, req.getStatus())) {
            int otherEnabledAdmins = countEnabledAdminsExcluding(id);
            boolean disableIt = "admin".equals(target.getRole()) && req.getStatus() != null && req.getStatus() == 0
                    || !"admin".equals(newRole);
            if (disableIt && otherEnabledAdmins <= 0) {
                throw new RuntimeException("系统必须保留至少一名可用管理员");
            }
        }

        // 应用变更
        boolean passwordChanged = false;
        if (req.getNickname() != null) {
            target.setNickname(req.getNickname().trim());
        }
        if (req.getPassword() != null && !req.getPassword().isBlank()) {
            // 明文存储仅限课设，生产环境需加盐哈希
            target.setPassword(req.getPassword());
            passwordChanged = true;
        }
        if (roleChanged) {
            target.setRole(newRole);
            if ("merchant".equals(newRole)) {
                createShop(id, req);
            }
        }
        // 已是商家且填了店铺信息：同步店铺名称/地址
        if ("merchant".equals(target.getRole())) {
            Shop shop = shopMapper.selectOne(new QueryWrapper<Shop>().eq("user_id", id));
            if (shop != null) {
                if (req.getShopName() != null && !req.getShopName().isBlank()) {
                    shop.setName(req.getShopName().trim());
                }
                if (req.getShopAddress() != null) {
                    shop.setAddress(req.getShopAddress().trim());
                }
                shopMapper.updateById(shop);
            }
        }
        if (req.getStatus() != null) {
            target.setStatus(req.getStatus() == 0 ? 0 : 1);
        }
        userMapper.updateById(target);
        // 改密、禁用、角色变更后让该账号所有旧 token 立即失效（避免禁用后重新启用复活旧会话）
        boolean revokeTokens = passwordChanged || roleChanged || (req.getStatus() != null && req.getStatus() == 0);
        if (revokeTokens) {
            tokenMapper.delete(new QueryWrapper<com.example.blindbox.entity.Token>().eq("user_id", id));
        }
        return toUserMap(userMapper.selectById(id));
    }

    // ========== 删除 ==========

    @Transactional
    public void deleteUser(Long id) {
        // 先锁用户行，再删 token，保持与登录一致的锁顺序
        User target = userMapper.selectOne(new QueryWrapper<User>().eq("id", id).last("FOR UPDATE"));
        if (target == null) {
            throw new RuntimeException("用户不存在");
        }
        Long me = UserContext.get().getId();
        if (me.equals(id)) {
            throw new RuntimeException("不能删除自己");
        }
        if (hasShop(id)) {
            throw new RuntimeException("该账号绑定店铺及业务数据，无法删除，请改用禁用");
        }
        if (ordersMapper.selectCount(new QueryWrapper<com.example.blindbox.entity.Orders>().eq("user_id", id)) > 0
                || reviewMapper.selectCount(new QueryWrapper<com.example.blindbox.entity.Review>().eq("user_id", id)) > 0) {
            throw new RuntimeException("该账号存在订单/评价等业务数据，无法删除，请改用禁用");
        }
        if ("admin".equals(target.getRole()) && countEnabledAdminsExcluding(id) <= 0) {
            throw new RuntimeException("系统必须保留至少一名可用管理员");
        }
        tokenMapper.delete(new QueryWrapper<com.example.blindbox.entity.Token>().eq("user_id", id));
        userMapper.deleteById(id);
    }

    // ========== 校验与保护辅助 ==========

    private void validateBase(AdminUserRequest req) {
        if (isBlank(req.getUsername())) {
            throw new RuntimeException("用户名不能为空");
        }
        if (isBlank(req.getPassword())) {
            throw new RuntimeException("密码不能为空");
        }
        if (req.getRole() == null || !ROLES.contains(req.getRole())) {
            throw new RuntimeException("角色必须为 customer / merchant / admin");
        }
    }

    private void validateFieldLengths(AdminUserRequest req, boolean create) {
        if (create && req.getUsername() != null && req.getUsername().trim().length() > 50) {
            throw new RuntimeException("用户名不能超过 50 个字符");
        }
        if (req.getPassword() != null && req.getPassword().length() > 100) {
            throw new RuntimeException("密码不能超过 100 个字符");
        }
        if (req.getNickname() != null && req.getNickname().trim().length() > 50) {
            throw new RuntimeException("昵称不能超过 50 个字符");
        }
        if (req.getShopName() != null && req.getShopName().trim().length() > 100) {
            throw new RuntimeException("店铺名称不能超过 100 个字符");
        }
        if (req.getShopAddress() != null && req.getShopAddress().trim().length() > 200) {
            throw new RuntimeException("店铺地址不能超过 200 个字符");
        }
    }

    private boolean hasShop(Long userId) {
        return shopMapper.selectCount(new QueryWrapper<Shop>().eq("user_id", userId)) > 0;
    }

    private int countEnabledAdminsExcluding(Long excludeId) {
        Long count = userMapper.selectCount(new QueryWrapper<User>()
                .eq("role", "admin")
                .eq("status", 1)
                .ne("id", excludeId));
        return count == null ? 0 : count.intValue();
    }

    /** 变更后目标是否属于 admin 身份（用于管理员保底判断） */
    private boolean isOrBecomesAdmin(String oldRole, String newRole, Integer status) {
        return "admin".equals(oldRole) || "admin".equals(newRole);
    }

    private boolean isBlank(String s) {
        return s == null || s.isBlank();
    }
}
