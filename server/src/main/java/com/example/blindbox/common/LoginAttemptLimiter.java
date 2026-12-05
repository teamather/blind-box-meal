package com.example.blindbox.common;

import org.springframework.stereotype.Component;

import java.util.ArrayDeque;
import java.util.Deque;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * 登录失败限流（单机内存版）：同一 IP + 用户名 1 分钟内失败 10 次后临时拒绝登录。
 * 课设未引入 Redis，多实例部署时应替换为集中式限流。
 */
@Component
public class LoginAttemptLimiter {

    private static final int MAX_FAILURES = 10;
    private static final long WINDOW_MILLIS = 60_000L;
    private static final int MAX_KEYS = 4096;

    private final Map<String, Deque<Long>> failures = new ConcurrentHashMap<>();

    public synchronized boolean isBlocked(String key) {
        Deque<Long> records = failures.get(key);
        if (records == null) {
            return false;
        }
        long now = System.currentTimeMillis();
        while (!records.isEmpty() && now - records.peekFirst() > WINDOW_MILLIS) {
            records.pollFirst();
        }
        if (records.isEmpty()) {
            failures.remove(key);
            return false;
        }
        return records.size() >= MAX_FAILURES;
    }

    public synchronized void recordFailure(String key) {
        long now = System.currentTimeMillis();
        Deque<Long> records = failures.computeIfAbsent(key, k -> new ArrayDeque<>());
        while (!records.isEmpty() && now - records.peekFirst() > WINDOW_MILLIS) {
            records.pollFirst();
        }
        records.addLast(now);
        if (records.size() > MAX_FAILURES) {
            records.pollFirst();
        }
        prune(now);
    }

    public synchronized void reset(String key) {
        failures.remove(key);
    }

    /** 限制 Map 大小，防止攻击者用大量随机用户名/IP 撑爆内存 */
    private void prune(long now) {
        if (failures.size() <= MAX_KEYS) {
            return;
        }
        failures.entrySet().removeIf(entry -> {
            Deque<Long> records = entry.getValue();
            while (!records.isEmpty() && now - records.peekFirst() > WINDOW_MILLIS) {
                records.pollFirst();
            }
            return records.isEmpty();
        });
        while (failures.size() > MAX_KEYS) {
            String oldestKey = null;
            long oldestTime = Long.MAX_VALUE;
            for (Map.Entry<String, Deque<Long>> entry : failures.entrySet()) {
                Long last = entry.getValue().peekLast();
                if (last != null && last < oldestTime) {
                    oldestTime = last;
                    oldestKey = entry.getKey();
                }
            }
            if (oldestKey == null) {
                break;
            }
            failures.remove(oldestKey);
        }
    }
}
