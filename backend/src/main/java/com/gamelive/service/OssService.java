package com.gamelive.service;

import com.aliyun.oss.OSS;
import com.aliyun.oss.OSSClientBuilder;
import com.aliyun.oss.OSSException;
import com.aliyun.oss.common.auth.CredentialsProviderFactory;
import com.aliyun.oss.common.auth.EnvironmentVariableCredentialsProvider;
import com.aliyun.oss.model.*;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import jakarta.annotation.PostConstruct;
import jakarta.annotation.PreDestroy;
import java.io.*;
import java.net.URL;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.*;

/**
 * 阿里云 OSS 文件存储服务
 * 处理录音文件、图片等资源的上传和管理
 */
@Service
@Slf4j
public class OssService {

    @Value("${aliyun.oss.endpoint:}")
    private String endpoint;

    @Value("${aliyun.oss.bucket-name:}")
    private String bucketName;

    @Value("${aliyun.oss.access-key-id:}")
    private String accessKeyId;

    @Value("${aliyun.oss.access-key-secret:}")
    private String accessKeySecret;

    @Value("${aliyun.oss.custom-domain:}")
    private String customDomain;

    @Value("${aliyun.oss.cdn-domain:}")
    private String cdnDomain;

    @Value("${aliyun.oss.region:}")
    private String region;

    private OSS ossClient;

    // 存储路径前缀
    public static final String PREFIX_AUDIO = "audio/";        // 录音文件
    public static final String PREFIX_IMAGE = "images/";        // 图片
    public static final String PREFIX_AVATAR = "avatars/";      // 头像
    public static final String PREFIX_GIFT = "gifts/";          // 礼物图标
    public static final String PREFIX_RECORDING = "recordings/"; // 直播录制
    public static final String PREFIX_VIDEO = "videos/";        // 视频文件
    public static final String PREFIX_LIVENESS = "liveness/";   // 活体检测记录

    @PostConstruct
    public void init() {
        if (endpoint != null && !endpoint.isEmpty()) {
            try {
                // 优先使用环境变量中的凭证
                EnvironmentVariableCredentialsProvider credentialsProvider = 
                    CredentialsProviderFactory.newEnvironmentVariableCredentialsProvider();
                
                ossClient = new OSSClientBuilder().build(endpoint, credentialsProvider);
                log.info("OSS client initialized with environment credentials");
            } catch (Exception e) {
                // 回退到配置文件的凭证
                if (accessKeyId != null && !accessKeyId.isEmpty()) {
                    ossClient = new OSSClientBuilder().build(endpoint, accessKeyId, accessKeySecret);
                    log.info("OSS client initialized with config credentials");
                } else {
                    log.warn("OSS not configured, file uploads will be disabled");
                }
            }
        }
    }

    @PreDestroy
    public void destroy() {
        if (ossClient != null) {
            ossClient.shutdown();
            log.info("OSS client destroyed");
        }
    }

    /**
     * 检查 OSS 是否可用
     */
    public boolean isConfigured() {
        return ossClient != null && bucketName != null && !bucketName.isEmpty();
    }

    /**
     * 上传本地文件到 OSS
     */
    public UploadResult uploadFile(File file, String prefix) {
        if (!isConfigured()) {
            throw new RuntimeException("OSS not configured");
        }

        try {
            String objectName = generateObjectName(prefix, file.getName());
            
            PutObjectRequest request = new PutObjectRequest(bucketName, objectName, file);
            PutObjectResult result = ossClient.putObject(request);
            
            String url = getFileUrl(objectName);
            
            log.info("File uploaded to OSS: {}, url: {}", objectName, url);
            
            return UploadResult.builder()
                    .objectName(objectName)
                    .url(url)
                    .etag(result.getETag())
                    .success(true)
                    .build();
                    
        } catch (OSSException e) {
            log.error("OSS upload failed: {}", e.getMessage(), e);
            throw new RuntimeException("Upload failed: " + e.getMessage());
        }
    }

    /**
     * 上传 MultipartFile 到 OSS
     */
    public UploadResult uploadFile(MultipartFile file, String prefix) {
        if (!isConfigured()) {
            throw new RuntimeException("OSS not configured");
        }

        try {
            String originalFilename = file.getOriginalFilename();
            if (originalFilename == null) {
                originalFilename = "unknown";
            }
            
            String objectName = generateObjectName(prefix, originalFilename);
            
            InputStream inputStream = file.getInputStream();
            PutObjectRequest request = new PutObjectRequest(bucketName, objectName, inputStream, getMetadata(file));
            PutObjectResult result = ossClient.putObject(request);
            
            String url = getFileUrl(objectName);
            
            log.info("MultipartFile uploaded: {}, url: {}", objectName, url);
            
            return UploadResult.builder()
                    .objectName(objectName)
                    .url(url)
                    .etag(result.getETag())
                    .success(true)
                    .build();
                    
        } catch (IOException e) {
            log.error("Failed to read file: {}", e.getMessage(), e);
            throw new RuntimeException("Failed to read file: " + e.getMessage());
        } catch (OSSException e) {
            log.error("OSS upload failed: {}", e.getMessage(), e);
            throw new RuntimeException("Upload failed: " + e.getMessage());
        }
    }

    /**
     * 上传录音文件（从 SRS 录制目录）
     */
    public UploadResult uploadRecording(File localFile, String roomId, String sessionId) {
        String prefix = PREFIX_RECORDING + roomId + "/" + sessionId + "/";
        UploadResult result = uploadFile(localFile, prefix);
        result.setRoomId(roomId);
        result.setSessionId(sessionId);
        return result;
    }

    /**
     * 上传字节数组
     */
    public UploadResult uploadBytes(byte[] data, String objectName, String contentType) {
        if (!isConfigured()) {
            throw new RuntimeException("OSS not configured");
        }

        try {
            ObjectMetadata metadata = new ObjectMetadata();
            metadata.setContentType(contentType);
            PutObjectRequest request = new PutObjectRequest(bucketName, objectName, new ByteArrayInputStream(data), metadata);
            PutObjectResult result = ossClient.putObject(request);
            
            return UploadResult.builder()
                    .objectName(objectName)
                    .url(getFileUrl(objectName))
                    .etag(result.getETag())
                    .success(true)
                    .build();
                    
        } catch (OSSException e) {
            log.error("OSS upload failed: {}", e.getMessage(), e);
            throw new RuntimeException("Upload failed: " + e.getMessage());
        }
    }

    /**
     * 生成带签名的下载链接
     */
    public String generateSignedUrl(String objectName, long expirationSeconds) {
        if (!isConfigured()) {
            throw new RuntimeException("OSS not configured");
        }

        try {
            Date expiration = new Date(System.currentTimeMillis() + expirationSeconds * 1000);
            URL url = ossClient.generatePresignedUrl(bucketName, objectName, expiration);
            return url.toString();
        } catch (OSSException e) {
            log.error("Failed to generate signed URL: {}", e.getMessage(), e);
            throw new RuntimeException("Failed to generate URL: " + e.getMessage());
        }
    }

    /**
     * 获取文件访问 URL
     */
    public String getFileUrl(String objectName) {
        if (cdnDomain != null && !cdnDomain.isEmpty()) {
            // 使用 CDN 域名
            return "https://" + cdnDomain + "/" + objectName;
        } else if (customDomain != null && !customDomain.isEmpty()) {
            // 使用自定义域名
            return "https://" + customDomain + "/" + objectName;
        } else {
            // 使用默认 OSS URL
            return "https://" + bucketName + "." + endpoint + "/" + objectName;
        }
    }

    /**
     * 删除文件
     */
    public boolean deleteFile(String objectName) {
        if (!isConfigured()) {
            return false;
        }

        try {
            ossClient.deleteObject(bucketName, objectName);
            log.info("File deleted from OSS: {}", objectName);
            return true;
        } catch (OSSException e) {
            log.error("Failed to delete file: {}", e.getMessage(), e);
            return false;
        }
    }

    /**
     * 检查文件是否存在
     */
    public boolean fileExists(String objectName) {
        if (!isConfigured()) {
            return false;
        }

        try {
            return ossClient.doesObjectExist(bucketName, objectName);
        } catch (OSSException e) {
            return false;
        }
    }

    /**
     * 获取文件信息
     */
    public OssFileInfo getFileInfo(String objectName) {
        if (!isConfigured()) {
            return null;
        }

        try {
            ObjectMetadata metadata = ossClient.getObjectMetadata(bucketName, objectName);
            return OssFileInfo.builder()
                    .objectName(objectName)
                    .size(metadata.getContentLength())
                    .contentType(metadata.getContentType())
                    .lastModified(metadata.getLastModified())
                    .etag(metadata.getETag())
                    .build();
        } catch (OSSException e) {
            log.error("Failed to get file info: {}", e.getMessage(), e);
            return null;
        }
    }

    /**
     * 批量上传录音文件
     */
    public List<UploadResult> uploadRecordings(List<File> files, String roomId, String sessionId) {
        List<UploadResult> results = new ArrayList<>();
        String prefix = PREFIX_RECORDING + roomId + "/" + sessionId + "/";
        
        for (File file : files) {
            try {
                results.add(uploadFile(file, prefix));
            } catch (Exception e) {
                log.error("Failed to upload recording file: {}", file.getName(), e);
                results.add(UploadResult.builder()
                        .objectName(file.getName())
                        .success(false)
                        .errorMessage(e.getMessage())
                        .build());
            }
        }
        
        return results;
    }

    /**
     * 复制文件
     */
    public boolean copyFile(String sourceObject, String targetObject) {
        if (!isConfigured()) {
            return false;
        }

        try {
            CopyObjectRequest request = new CopyObjectRequest(bucketName, sourceObject, bucketName, targetObject);
            ossClient.copyObject(request);
            log.info("File copied: {} -> {}", sourceObject, targetObject);
            return true;
        } catch (OSSException e) {
            log.error("Failed to copy file: {}", e.getMessage(), e);
            return false;
        }
    }

    /**
     * 创建存储空间（如果不存在）
     */
    public void createBucketIfNotExists() {
        if (!isConfigured()) {
            return;
        }

        try {
            if (!ossClient.doesBucketExist(bucketName)) {
                ossClient.createBucket(bucketName);
                log.info("Bucket created: {}", bucketName);
                
                // 设置生命周期规则（录音文件保留30天）
                setLifecycleRules();
            }
        } catch (OSSException e) {
            log.error("Failed to create bucket: {}", e.getMessage(), e);
        }
    }

    /**
     * 设置生命周期规则
     */
    private void setLifecycleRules() {
        try {
            LifecycleRule rule = new LifecycleRule();
            rule.setId("recording-expiration");
            rule.setPrefix(PREFIX_RECORDING);
            rule.setStatus(LifecycleRule.RuleStatus.Enabled);
            rule.setExpirationDays(30);
            
            SetBucketLifecycleRequest request = new SetBucketLifecycleRequest(bucketName);
            request.AddLifecycleRule(rule);
            ossClient.setBucketLifecycle(request);
            
            log.info("Lifecycle rules set for bucket: {}", bucketName);
        } catch (OSSException e) {
            log.warn("Failed to set lifecycle rules: {}", e.getMessage());
        }
    }

    /**
     * 生成对象名称
     */
    private String generateObjectName(String prefix, String originalName) {
        String date = LocalDate.now().format(DateTimeFormatter.ofPattern("yyyy/MM/dd"));
        String uuid = UUID.randomUUID().toString().replace("-", "").substring(0, 12);
        String extension = getFileExtension(originalName);
        
        return prefix + date + "/" + uuid + extension;
    }

    /**
     * 获取文件扩展名
     */
    private String getFileExtension(String filename) {
        if (filename == null || !filename.contains(".")) {
            return "";
        }
        return filename.substring(filename.lastIndexOf("."));
    }

    /**
     * 获取文件元数据
     */
    private ObjectMetadata getMetadata(MultipartFile file) {
        ObjectMetadata metadata = new ObjectMetadata();
        metadata.setContentType(file.getContentType());
        metadata.setContentLength(file.getSize());
        metadata.setHeader("x-oss-object-acl", "public-read");
        return metadata;
    }

    /**
     * 上传结果
     */
    @lombok.Data
    @lombok.Builder
    @lombok.NoArgsConstructor
    @lombok.AllArgsConstructor
    public static class UploadResult {
        private String objectName;
        private String url;
        private String etag;
        private boolean success;
        private String errorMessage;
        private String roomId;
        private String sessionId;
    }

    /**
     * 文件信息
     */
    @lombok.Data
    @lombok.Builder
    @lombok.NoArgsConstructor
    @lombok.AllArgsConstructor
    public static class OssFileInfo {
        private String objectName;
        private long size;
        private String contentType;
        private java.util.Date lastModified;
        private String etag;
    }
}
