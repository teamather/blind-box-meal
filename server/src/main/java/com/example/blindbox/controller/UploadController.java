package com.example.blindbox.controller;

import com.example.blindbox.common.Result;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.io.File;
import java.io.IOException;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

@RestController
@RequestMapping("/api/upload")
@RequiredArgsConstructor
public class UploadController {

    private static final Set<String> ALLOWED_EXTENSIONS = Set.of(".jpg", ".jpeg", ".png", ".gif", ".webp", ".bmp");

    @Value("${upload.dir}")
    private String uploadDir;

    @PostMapping
    public Result<Map<String, String>> upload(@RequestParam("file") MultipartFile file) throws IOException {
        if (file.isEmpty()) {
            return Result.fail("请选择文件");
        }
        String original = file.getOriginalFilename();
        String ext = "";
        if (original != null && original.contains(".")) {
            ext = original.substring(original.lastIndexOf(".")).toLowerCase(Locale.ROOT);
        }
        // 只允许图片：避免上传 html/svg/js 等文件被同源直出导致存储型 XSS
        if (!ALLOWED_EXTENSIONS.contains(ext)) {
            return Result.fail("仅支持上传 jpg/jpeg/png/gif/webp/bmp 格式的图片");
        }
        String fileName = UUID.randomUUID().toString().replace("-", "") + ext;
        // 必须用绝对路径：transferTo(相对路径) 会被解析到 Servlet 容器临时目录导致失败
        File dir = new File(uploadDir).getAbsoluteFile();
        if (!dir.exists()) {
            dir.mkdirs();
        }
        File dest = new File(dir, fileName);
        file.transferTo(dest);

        // 使用相对路径：部署到 Linux/Nginx 后前端可自动根据当前域名访问
        String url = "/uploads/" + fileName;
        Map<String, String> result = new HashMap<>();
        result.put("url", url);
        return Result.ok(result);
    }
}
