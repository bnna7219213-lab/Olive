package com.gamelive.service;

import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardCopyOption;
import java.util.UUID;

/**
 * 文件存储服务
 */
@Service
@Slf4j
public class FileStorageService {

    @Value("${olive.upload.base-dir:uploads}")
    private String baseDir;

    @Value("${olive.upload.max-size:5242880}") // 5MB
    private long maxFileSize;

    /**
     * 存储文件
     */
    public String storeFile(MultipartFile file, String subDir) throws IOException {
        if (file.isEmpty()) {
            throw new RuntimeException("文件不能为空");
        }

        if (file.getSize() > maxFileSize) {
            throw new RuntimeException("文件大小不能超过5MB");
        }

        // 生成唯一文件名
        String originalFilename = file.getOriginalFilename();
        String extension = "";
        if (originalFilename != null && originalFilename.contains(".")) {
            extension = originalFilename.substring(originalFilename.lastIndexOf("."));
        }
        String fileName = UUID.randomUUID().toString() + extension;

        // 创建目录
        Path targetDir = Paths.get(baseDir, subDir);
        if (!Files.exists(targetDir)) {
            Files.createDirectories(targetDir);
        }

        // 保存文件
        Path targetPath = targetDir.resolve(fileName);
        Files.copy(file.getInputStream(), targetPath, StandardCopyOption.REPLACE_EXISTING);

        // 返回访问路径
        String relativePath = "/" + subDir + "/" + fileName;
        log.info("File stored: {}", relativePath);

        return relativePath;
    }

    /**
     * 删除文件
     */
    public boolean deleteFile(String relativePath) {
        try {
            Path filePath = Paths.get(baseDir, relativePath.substring(1)); // 去掉开头的/
            return Files.deleteIfExists(filePath);
        } catch (IOException e) {
            log.error("Failed to delete file: {}", relativePath, e);
            return false;
        }
    }

    /**
     * 获取文件绝对路径
     */
    public Path getFilePath(String relativePath) {
        return Paths.get(baseDir, relativePath.substring(1));
    }
}
