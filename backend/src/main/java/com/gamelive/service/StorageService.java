package com.gamelive.service;

import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import lombok.AllArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import jakarta.annotation.PostConstruct;
import java.io.File;
import java.io.IOException;
import java.io.InputStream;
import java.nio.file.DirectoryStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Date;
import java.util.List;
import java.util.UUID;
import java.util.stream.Stream;

/**
 * 本地磁盘文件存储服务
 *
 * 替代原阿里云 OSS 实现（OssService 已删除，依赖已从 pom.xml 移除）。
 * 选择本地存储的原因：OSS 按存储量+流量+请求次数计费，直播平台的
 * 头像/图片/直播录制属于高频写入且带宽敏感的负载，成本随用户量线性上升。
 * 本地磁盘由应用自身托管静态访问（见 StorageWebConfig 的 /uploads/** 映射），
 * 零外部依赖、零账单、零网络往返，符合本项目"单后端自包含"的架构取向。
 *
 * 权衡（已知的代价，写在这里以免被误认为免费）：
 * - 单机磁盘容量成为上限；多实例部署时各节点文件不共享，需要挂载共享卷（NFS/EBS）
 *   或后续切回对象存储。
 * - 没有 CDN 加速；文件直连应用实例，大文件并发下载会挤占应用带宽。
 * - 没有云端多副本冗余，磁盘损坏即数据丢失，需要自己备份。
 *
 * 对外 API 与原 OssService 保持一致，调用方（FileController、SrsCallbackService）
 * 只需把类型名换掉，方法签名与返回结构不变。
 */
@Service
@Slf4j
public class StorageService {

    /** 文件落盘根目录（绝对路径或相对启动目录）；@Value 只能注入 String，
     *  由 init() 转成 Path */
    @Value("${file.storage.base-dir:./uploads}")
    private final String baseDir;

    /** 对外访问的 URL 前缀，必须与 StorageWebConfig 注册的静态资源路径一致 */
    @Value("${file.storage.base-url:/uploads}")
    private final String baseUrl;

    /** 直播录制保留天数，<=0 表示不自动清理 */
    @Value("${file.storage.recording-retention-days:30}")
    private final int recordingRetentionDays;

    // 存储路径前缀
    public static final String PREFIX_AUDIO = "audio/";        // 录音文件
    public static final String PREFIX_IMAGE = "images/";        // 图片
    public static final String PREFIX_AVATAR = "avatars/";      // 头像
    public static final String PREFIX_GIFT = "gifts/";          // 礼物图标
    public static final String PREFIX_RECORDING = "recordings/"; // 直播录制
    public static final String PREFIX_VIDEO = "videos/";        // 视频文件
    public static final String PREFIX_LIVENESS = "liveness/";   // 活体检测记录

    /** 是否对 /uploads/** 开跨域（前端直接加载房间封面/礼物图标/回放时需要） */
    @Value("${file.storage.cors-enabled:true}")
    private final boolean corsEnabled;

    private Path root;

    /**
     * 显式构造器（不用 @RequiredArgsConstructor）：
     * 本类同时使用了 Spring 的 @Value 字段注入，Lombok 的构造器生成与字段注入
     * 混用时行为不稳定（同项目内已观察到 @RequiredArgsConstructor 未生成本文件
     * 的构造器）。显式写出全部配置项，语义更清楚，也便于脱离容器做单测。
     */
    public StorageService(String baseDir, String baseUrl,
                          int recordingRetentionDays, boolean corsEnabled) {
        this.baseDir = baseDir;
        this.baseUrl = baseUrl;
        this.recordingRetentionDays = recordingRetentionDays;
        this.corsEnabled = corsEnabled;
    }

    /** Spring 用：无参 + @Value 字段注入（保留兼容，corsEnabled 给默认值） */
    public StorageService() {
        this("./uploads", "/uploads", 30, true);
    }

    @PostConstruct
    public void init() {
        try {
            root = Path.of(baseDir).toAbsolutePath().normalize();
            Files.createDirectories(root);
            log.info("本地存储初始化完成: root={}, baseUrl={}, 录制保留{}天", root, baseUrl, recordingRetentionDays);
        } catch (IOException e) {
            log.error("无法创建存储根目录 {}: {}", baseDir, e.getMessage(), e);
            throw new IllegalStateException("存储目录初始化失败: " + baseDir, e);
        }
    }

    /**
     * 检查存储是否可用。本地存储始终可用（目录在 init 中创建失败会直接抛异常阻止启动）。
     * 保留该方法是为了兼容原有调用点的降级判断逻辑。
     */
    public boolean isConfigured() {
        return root != null && Files.isDirectory(root);
    }

    /** 对外访问 URL 前缀，供 /api/files/status 返回给前端拼完整地址 */
    public String getBaseUrl() {
        return baseUrl;
    }

    /** 落盘根目录的绝对路径，供运维核对磁盘用量 */
    public String getBaseDir() {
        return root.toAbsolutePath().toString();
    }

    // ============================================================
    // 上传
    // ============================================================

    /**
     * 上传本地文件
     */
    public UploadResult uploadFile(File file, String prefix) {
        requireConfigured();
        if (file == null || !file.isFile()) {
            throw new IllegalArgumentException("待上传文件不存在: " + file);
        }
        String objectName = generateObjectName(prefix, file.getName());
        return writeAndReturn(objectName, target ->
                Files.copy(file.toPath(), target, java.nio.file.StandardCopyOption.REPLACE_EXISTING),
                file.length());
    }

    /**
     * 上传 MultipartFile
     */
    public UploadResult uploadFile(MultipartFile file, String prefix) {
        requireConfigured();
        if (file == null || file.isEmpty()) {
            throw new IllegalArgumentException("上传文件为空");
        }
        String original = file.getOriginalFilename();
        String objectName = generateObjectName(prefix, original == null ? "unknown" : original);
        return writeAndReturn(objectName, target -> {
            try (java.io.InputStream in = file.getInputStream();
                 java.io.FileOutputStream out = new java.io.FileOutputStream(target.toFile())) {
                in.transferTo(out);
            }
        }, file.getSize());
    }

    /**
     * 上传字节数组
     */
    public UploadResult uploadBytes(byte[] data, String objectName, String contentType) {
        requireConfigured();
        if (data == null) {
            throw new IllegalArgumentException("上传数据为空");
        }
        // objectName 由调用方给定，仍需做路径穿越防护
        sanitizeObject(objectName);
        // contentType 本地存储无法持久化，仅用于日志留痕
        log.debug("上传字节数组 {} bytes, contentType={}", data.length, contentType);
        return writeAndReturn(objectName, target -> Files.write(target, data), data.length);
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
     * 批量上传录音文件
     */
    public List<UploadResult> uploadRecordings(List<File> files, String roomId, String sessionId) {
        List<UploadResult> results = new ArrayList<>();
        String prefix = PREFIX_RECORDING + roomId + "/" + sessionId + "/";
        for (File file : files) {
            try {
                UploadResult r = uploadFile(file, prefix);
                r.setRoomId(roomId);
                r.setSessionId(sessionId);
                results.add(r);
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

    // ============================================================
    // 读取 / 管理
    // ============================================================

    /**
     * 生成访问链接。
     *
     * 本地静态资源由应用直接托管，天然不需要签名鉴权，因此忽略
     * expirationSeconds 直接返回公开访问 URL。原 OSS 场景下这是有安全
     * 含义的参数，前端若依赖"链接会过期"的行为需要注意此差异。
     */
    public String generateSignedUrl(String objectName, long expirationSeconds) {
        return getFileUrl(sanitizeObject(objectName));
    }

    /**
     * 获取文件访问 URL
     */
    public String getFileUrl(String objectName) {
        String base = baseUrl.endsWith("/") ? baseUrl.substring(0, baseUrl.length() - 1) : baseUrl;
        String name = objectName.startsWith("/") ? objectName : "/" + objectName;
        return base + name;
    }

    /**
     * 删除文件
     */
    public boolean deleteFile(String objectName) {
        requireConfigured();
        try {
            Path target = resolve(sanitizeObject(objectName));
            boolean deleted = Files.deleteIfExists(target);
            if (deleted) {
                log.info("File deleted: {}", objectName);
            }
            return deleted;
        } catch (IOException e) {
            log.error("Failed to delete file {}: {}", objectName, e.getMessage(), e);
            return false;
        }
    }

    /**
     * 检查文件是否存在
     */
    public boolean fileExists(String objectName) {
        return Files.isRegularFile(resolve(sanitizeObject(objectName)));
    }

    /**
     * 获取文件信息
     */
    public StorageFileInfo getFileInfo(String objectName) {
        try {
            Path target = resolve(sanitizeObject(objectName));
            if (!Files.isRegularFile(target)) {
                return null;
            }
            return StorageFileInfo.builder()
                    .objectName(objectName)
                    .size(Files.size(target))
                    .contentType(guessContentType(target))
                    .lastModified(new Date(Files.getLastModifiedTime(target).toMillis()))
                    .build();
        } catch (IOException e) {
            log.error("Failed to get file info {}: {}", objectName, e.getMessage(), e);
            return null;
        }
    }

    /**
     * 列出某前缀下的文件（替代 OSS 的 ListObjectsV2Request，用于清理/统计/管理后台）。
     *
     * @param prefix 对象名前缀，可为空表示根目录
     * @param limit  最多返回条数（按文件名字典序）
     */
    public List<StorageFileInfo> listFiles(String prefix, int limit) {
        requireConfigured();
        List<StorageFileInfo> result = new ArrayList<>();
        String p = (prefix == null || prefix.isEmpty()) ? "" : sanitizeObject(prefix);
        Path dir = p.isEmpty() ? root : resolve(p);
        if (!Files.isDirectory(dir)) {
            return result;
        }
        try (DirectoryStream<Path> ds = Files.newDirectoryStream(dir)) {
            for (Path entry : ds) {
                if (Files.isRegularFile(entry) && result.size() < limit) {
                    Path rel = root.relativize(entry);
                    // Windows 上用反斜杠分隔，统一换成对象名的正斜杠
                    result.add(StorageFileInfo.builder()
                            .objectName(rel.toString().replace('\\', '/'))
                            .size(Files.size(entry))
                            .contentType(guessContentType(entry))
                            .lastModified(new Date(Files.getLastModifiedTime(entry).toMillis()))
                            .build());
                }
            }
        } catch (IOException e) {
            log.error("列出目录 {} 失败: {}", dir, e.getMessage(), e);
        }
        return result;
    }

    /**
     * 复制文件
     */
    public boolean copyFile(String sourceObject, String targetObject) {
        requireConfigured();
        try {
            Path src = resolve(sanitizeObject(sourceObject));
            Path dst = resolve(sanitizeObject(targetObject));
            if (!Files.isRegularFile(src)) {
                return false;
            }
            Files.createDirectories(dst.getParent());
            Files.copy(src, dst, java.nio.file.StandardCopyOption.REPLACE_EXISTING);
            log.info("File copied: {} -> {}", sourceObject, targetObject);
            return true;
        } catch (IOException e) {
            log.error("Failed to copy file {} -> {}: {}", sourceObject, targetObject, e.getMessage(), e);
            return false;
        }
    }

    /**
     * 确保存储目录存在。对应原 OSS 的 createBucketIfNotExists。
     * 本地实现无需生命周期规则配置——录制文件的过期清理由
     * {@link #cleanupExpiredRecordings()} 定时任务负责。
     */
    public void createBucketIfNotExists() {
        try {
            Files.createDirectories(root);
        } catch (IOException e) {
            log.warn("Failed to ensure storage dir {}: {}", root, e.getMessage());
        }
    }

    // ============================================================
    // 定时清理（对应原 OSS 生命周期规则：录制文件保留 30 天）
    // ============================================================

    /**
     * 每天凌晨 3 点清理超期的直播录制文件。
     * 依赖 GameLiveApplication 上的 @EnableScheduling。
     * recording-retention-days <= 0 时关闭。
     */
    @Scheduled(cron = "0 0 3 * * *")
    public void cleanupExpiredRecordings() {
        if (recordingRetentionDays <= 0) {
            return;
        }
        Path recordingDir = root.resolve(PREFIX_RECORDING);
        if (!Files.isDirectory(recordingDir)) {
            return;
        }
        long cutoff = LocalDate.now().minusDays(recordingRetentionDays)
                .atStartOfDay(ZoneId.systemDefault()).toInstant().toEpochMilli();
        int removed = 0;
        try (Stream<Path> stream = Files.walk(recordingDir)) {
            for (Path p : (Iterable<Path>) stream::iterator) {
                if (!Files.isRegularFile(p)) {
                    continue;
                }
                if (Files.getLastModifiedTime(p).toMillis() < cutoff) {
                    Files.deleteIfExists(p);
                    removed++;
                }
            }
            // 顺手清掉空目录，避免累积大量空壳
            try (Stream<Path> dirs = Files.walk(recordingDir)) {
                dirs.filter(Files::isDirectory).sorted(java.util.Comparator.reverseOrder()).forEach(d -> {
                    try (DirectoryStream<Path> children = Files.newDirectoryStream(d)) {
                        if (!children.iterator().hasNext() && !d.equals(recordingDir)) {
                            Files.deleteIfExists(d);
                        }
                    } catch (IOException ignored) {
                    }
                });
            }
        } catch (IOException e) {
            log.warn("录制文件清理中断: {}", e.getMessage());
        }
        log.info("录制文件清理完成: 保留{}天, 删除{}个", recordingRetentionDays, removed);
    }

    // ============================================================
    // 内部工具
    // ============================================================

    private void requireConfigured() {
        if (!isConfigured()) {
            throw new RuntimeException("Storage not configured");
        }
    }

    /**
     * 把 objectName 解析成绝对路径并校验落在 root 之内，防止路径穿越。
     * /delete 和 /signed-url 接口直接接收前端传入的 objectName，必须校验。
     */
    private Path resolve(String objectName) {
        Path target = root.resolve(objectName).normalize();
        if (!target.startsWith(root)) {
            throw new IllegalArgumentException("非法的存储对象名: " + objectName);
        }
        return target;
    }

    /**
     * 对象名只做合法性校验（不重命名），因为调用方已经在用这个 key 做后续引用
     */
    private String sanitizeObject(String objectName) {
        if (objectName == null || objectName.isBlank()) {
            throw new IllegalArgumentException("对象名不能为空");
        }
        String normalized = objectName.replace('\\', '/').replaceFirst("^/+", "");
        if (normalized.equals("..") || normalized.startsWith("../")
                || normalized.contains("/../") || normalized.endsWith("/..") || normalized.contains("..")) {
            throw new IllegalArgumentException("非法的存储对象名: " + objectName);
        }
        return normalized;
    }

    private String generateObjectName(String prefix, String originalName) {
        String date = LocalDate.now().format(DateTimeFormatter.ofPattern("yyyy/MM/dd"));
        String uuid = UUID.randomUUID().toString().replace("-", "").substring(0, 12);
        return (prefix == null ? "" : prefix) + date + "/" + uuid + getFileExtension(originalName);
    }

    private String getFileExtension(String filename) {
        if (filename == null || !filename.contains(".")) {
            return "";
        }
        return filename.substring(filename.lastIndexOf("."));
    }

    private UploadResult writeAndReturn(String objectName,
                                        WriteOp op,
                                        long size) {
        try {
            Path target = resolve(objectName);
            Files.createDirectories(target.getParent());
            op.write(target);
            return UploadResult.builder()
                    .objectName(objectName)
                    .url(getFileUrl(objectName))
                    .etag(String.valueOf(size))
                    .contentType(guessContentType(target))
                    .size(size)
                    .success(true)
                    .build();
        } catch (IOException e) {
            log.error("Upload failed {}: {}", objectName, e.getMessage(), e);
            throw new RuntimeException("Upload failed: " + e.getMessage(), e);
        }
    }

    /** 写入动作：把数据写到 target，调用方负责关闭自己的流 */
    @FunctionalInterface
    private interface WriteOp {
        void write(Path target) throws IOException;
    }

    /** 根据扩展名粗判 MIME 类型，仅用于文件信息查询，不影响实际服务时的 Content-Type */
    private String guessContentType(Path p) {
        String name = p.getFileName().toString().toLowerCase();
        int dot = name.lastIndexOf('.');
        if (dot < 0) return "application/octet-stream";
        switch (name.substring(dot + 1)) {
            case "jpg": case "jpeg": return "image/jpeg";
            case "png": return "image/png";
            case "gif": return "image/gif";
            case "webp": return "image/webp";
            case "mp4": return "video/mp4";
            case "mov": return "video/quicktime";
            case "mp3": return "audio/mpeg";
            case "wav": return "audio/wav";
            case "ogg": return "audio/ogg";
            case "m4a": return "audio/mp4";
            case "flac": return "audio/flac";
            case "json": return "application/json";
            case "txt": return "text/plain";
            default: return "application/octet-stream";
        }
    }

    /** 上传结果，结构与原 OssService.UploadResult 完全一致 */
    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class UploadResult {
        private String objectName;
        private String url;
        private String etag;
        /** MIME 类型（与原 OssService.UploadResult 保持字段一致） */
        private String contentType;
        /** 文件字节数（与原 OssService.UploadResult 保持字段一致） */
        private long size;
        private boolean success;
        private String errorMessage;
        private String roomId;
        private String sessionId;
    }

    /** 文件信息（原 OssService.OssFileInfo） */
    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class StorageFileInfo {
        private String objectName;
        private long size;
        private String contentType;
        private Date lastModified;
        private String etag;
    }
}
