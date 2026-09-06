package com.gamelive.controller;

import com.gamelive.dto.response.ApiResponse;
import com.gamelive.service.StorageService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.io.File;
import java.io.IOException;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * 文件上传控制器
 */
@RestController
@RequestMapping("/api/files")
@RequiredArgsConstructor
@Slf4j
public class FileController {

    private final StorageService storageService;

    /**
     * 上传图片
     */
    @PostMapping("/upload/image")
    public ResponseEntity<ApiResponse<StorageService.UploadResult>> uploadImage(
            @RequestParam("file") MultipartFile file) {
        
        // 验证文件类型
        String contentType = file.getContentType();
        if (contentType == null || !contentType.startsWith("image/")) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error("只能上传图片文件"));
        }

        // 验证文件大小 (5MB)
        if (file.getSize() > 5 * 1024 * 1024) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error("图片大小不能超过5MB"));
        }

        try {
            StorageService.UploadResult result = storageService.uploadFile(file, StorageService.PREFIX_IMAGE);
            return ResponseEntity.ok(ApiResponse.success(result));
        } catch (Exception e) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error(e.getMessage()));
        }
    }

    /**
     * 上传头像
     */
    @PostMapping("/upload/avatar")
    public ResponseEntity<ApiResponse<StorageService.UploadResult>> uploadAvatar(
            @RequestParam("file") MultipartFile file) {
        
        if (file.getContentType() == null || !file.getContentType().startsWith("image/")) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error("只能上传图片文件"));
        }

        if (file.getSize() > 2 * 1024 * 1024) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error("头像大小不能超过2MB"));
        }

        try {
            StorageService.UploadResult result = storageService.uploadFile(file, StorageService.PREFIX_AVATAR);
            return ResponseEntity.ok(ApiResponse.success(result));
        } catch (Exception e) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error(e.getMessage()));
        }
    }

    /**
     * 上传视频文件（用于活体检测记录等场景）
     */
    @PostMapping("/upload/video")
    public ResponseEntity<ApiResponse<StorageService.UploadResult>> uploadVideo(
            @RequestParam("file") MultipartFile file,
            @RequestParam(required = false) String type) {

        // 验证文件类型
        String filename = file.getOriginalFilename();
        if (filename != null) {
            String ext = filename.substring(filename.lastIndexOf(".") + 1).toLowerCase();
            if (!ext.matches("mp4|mov|avi|mkv|webm|flv|m4v")) {
                return ResponseEntity.badRequest()
                        .body(ApiResponse.error("不支持的视频格式"));
            }
        }

        // 验证文件大小 (100MB)
        if (file.getSize() > 100 * 1024 * 1024) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error("视频文件不能超过100MB"));
        }

        try {
            // 根据类型选择存储路径，默认使用 videos/
            String prefix = StorageService.PREFIX_VIDEO;
            if ("liveness".equals(type)) {
                prefix = StorageService.PREFIX_LIVENESS + "videos/";
            } else if (type != null && !type.isEmpty()) {
                prefix = "videos/" + type + "/";
            }

            StorageService.UploadResult result = storageService.uploadFile(file, prefix);
            return ResponseEntity.ok(ApiResponse.success(result));
        } catch (Exception e) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error(e.getMessage()));
        }
    }

    /**
     * 上传活体检测图片（多张）
     */
    @PostMapping("/upload/liveness/batch")
    public ResponseEntity<ApiResponse<List<StorageService.UploadResult>>> uploadLivenessBatch(
            @RequestParam("files") List<MultipartFile> files,
            @RequestParam(required = false, defaultValue = "shake_head") String actionType) {

        if (files.isEmpty()) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error("文件列表不能为空"));
        }

        // 验证文件类型和大小
        for (MultipartFile file : files) {
            if (file.getContentType() == null || !file.getContentType().startsWith("image/")) {
                return ResponseEntity.badRequest()
                        .body(ApiResponse.error("只能上传图片文件"));
            }
            if (file.getSize() > 5 * 1024 * 1024) {
                return ResponseEntity.badRequest()
                        .body(ApiResponse.error("单张图片大小不能超过5MB"));
            }
        }

        try {
            String prefix = StorageService.PREFIX_LIVENESS + actionType + "/images/";
            List<StorageService.UploadResult> results = new ArrayList<>();

            for (MultipartFile file : files) {
                StorageService.UploadResult result = storageService.uploadFile(file, prefix);
                results.add(result);
            }

            return ResponseEntity.ok(ApiResponse.success(results));
        } catch (Exception e) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error(e.getMessage()));
        }
    }

    /**
     * 上传录音文件
     */
    @PostMapping("/upload/audio")
    public ResponseEntity<ApiResponse<StorageService.UploadResult>> uploadAudio(
            @RequestParam("file") MultipartFile file,
            @RequestParam String roomId,
            @RequestParam(required = false) String sessionId) {
        
        // 验证文件类型
        String filename = file.getOriginalFilename();
        if (filename != null) {
            String ext = filename.substring(filename.lastIndexOf(".") + 1).toLowerCase();
            if (!ext.matches("mp3|wav|ogg|m4a|aac|flac")) {
                return ResponseEntity.badRequest()
                        .body(ApiResponse.error("不支持的音频格式"));
            }
        }

        // 验证文件大小 (100MB)
        if (file.getSize() > 100 * 1024 * 1024) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error("音频文件不能超过100MB"));
        }

        try {
            StorageService.UploadResult result = storageService.uploadFile(file, 
                    StorageService.PREFIX_RECORDING + roomId + "/");
            return ResponseEntity.ok(ApiResponse.success(result));
        } catch (Exception e) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error(e.getMessage()));
        }
    }

    /**
     * 获取带签名的下载链接
     */
    @GetMapping("/signed-url")
    public ResponseEntity<ApiResponse<Map<String, String>>> getSignedUrl(
            @RequestParam String objectName,
            @RequestParam(defaultValue = "3600") long expireSeconds) {
        
        try {
            String signedUrl = storageService.generateSignedUrl(objectName, expireSeconds);
            return ResponseEntity.ok(ApiResponse.success(Map.of(
                    "url", signedUrl,
                    "expireSeconds", String.valueOf(expireSeconds)
            )));
        } catch (Exception e) {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error(e.getMessage()));
        }
    }

    /**
     * 删除文件
     */
    @DeleteMapping
    public ResponseEntity<ApiResponse<Void>> deleteFile(@RequestParam String objectName) {
        boolean success = storageService.deleteFile(objectName);
        if (success) {
            return ResponseEntity.ok(ApiResponse.success(null));
        } else {
            return ResponseEntity.badRequest()
                    .body(ApiResponse.error("删除失败"));
        }
    }

    /**
     * 检查本地存储是否可用
     */
    @GetMapping("/status")
    public ResponseEntity<ApiResponse<Map<String, Object>>> getStatus() {
        return ResponseEntity.ok(ApiResponse.success(Map.of(
                "configured", storageService.isConfigured(),
                "provider", "local-filesystem",
                "baseUrl", storageService.getBaseUrl(),
                "message", storageService.isConfigured() ? "本地存储已配置" : "本地存储未配置"
        )));
    }
}
