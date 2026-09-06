package com.example.demo

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.util.Log
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result

/**
 * ScreenCapturePlugin - 屏幕采集插件
 * 
 * MethodChannel: "screen_capture"
 * 
 * 方法:
 * - startCapture: 开始屏幕采集（不带推流）
 * - stopCapture: 停止屏幕采集
 * - startStreaming: 开始屏幕推流
 * - stopStreaming: 停止屏幕推流
 * - updatePipConfig: 更新画中画配置
 */
class ScreenCapturePlugin : FlutterPlugin, MethodCallHandler, ActivityAware {
    companion object {
        private const val TAG = "ScreenCapturePlugin"
        private const val SCREEN_CAPTURE_REQUEST_CODE = 1002
        
        // 静态实例，用于 MainActivity 调用
        var instance: ScreenCapturePlugin? = null
    }
    
    // 权限请求相关
    private var pendingResult: Result? = null
    private var pendingRtmpUrl: String = ""
    private var pendingWidth: Int = 1280
    private var pendingHeight: Int = 720
    private var pendingFrameRate: Int = 30
    private var pendingBitrate: Int = 2500000
    private var pendingEnablePip: Boolean = false
    private var pendingPipPosition: String = "topRight"
    
    // 成员变量
    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private var activity: Activity? = null
    private var screenStreamManager: ScreenStreamManager? = null
    
    // 是否正在请求权限（避免重复请求）
    private var isRequestingPermission = false
    
    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "screen_capture")
        channel.setMethodCallHandler(this)
        context = binding.applicationContext
        instance = this  // 保存实例
        Log.i(TAG, "ScreenCapturePlugin attached to engine")
    }
    
    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        instance = null  // 清除实例
        stopStreamingInternal()
        Log.i(TAG, "ScreenCapturePlugin detached from engine")
    }
    
    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        Log.d(TAG, "Activity attached")
    }
    
    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
        Log.d(TAG, "Activity detached for config changes")
    }
    
    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
        Log.d(TAG, "Activity reattached for config changes")
    }
    
    override fun onDetachedFromActivity() {
        activity = null
        Log.d(TAG, "Activity detached")
    }
    
    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "initialize" -> {
                result.success(true)
            }
            "getDisplays" -> {
                result.success(getDisplayList())
            }
            "startCapture" -> {
                val width = call.argument<Int>("width") ?: 1920
                val height = call.argument<Int>("height") ?: 1080
                val frameRate = call.argument<Int>("frameRate") ?: 30
                startScreenCapture(width, height, frameRate, result)
            }
            "stopCapture" -> {
                stopCaptureInternal()
                result.success(true)
            }
            "captureFrame" -> {
                captureFrame(result)
            }
            "startStreaming" -> {
                val rtmpUrl = call.argument<String>("rtmpUrl") ?: ""
                val width = call.argument<Int>("width") ?: 1280
                val height = call.argument<Int>("height") ?: 720
                val frameRate = call.argument<Int>("frameRate") ?: 30
                val bitrate = call.argument<Int>("bitrate") ?: 2500000
                val enablePip = call.argument<Boolean>("enablePip") ?: false
                val pipPosition = call.argument<String>("pipPosition") ?: "topRight"
                
                startScreenStreaming(rtmpUrl, width, height, frameRate, bitrate, enablePip, pipPosition, result)
            }
            "stopStreaming" -> {
                stopStreamingInternal()
                result.success(true)
            }
            "updatePipConfig" -> {
                val enabled = call.argument<Boolean>("enabled") ?: false
                val position = call.argument<String>("position") ?: "topRight"

                screenStreamManager?.updatePipConfig(enabled, position)
                result.success(true)
            }
            "getStreamFilePath" -> {
                val path = screenStreamManager?.getH264FilePath()
                result.success(path ?: "")
            }
            else -> {
                result.notImplemented()
            }
        }
    }
    
    /**
     * 开始屏幕采集（不带推流）
     */
    private fun startScreenCapture(width: Int, height: Int, frameRate: Int, result: Result) {
        if (isRequestingPermission) {
            result.error("PERMISSION_PENDING", "Permission request already in progress", null)
            return
        }
        
        val activity = this.activity ?: run {
            result.error("NO_ACTIVITY", "Activity not available", null)
            return
        }
        
        isRequestingPermission = true
        pendingResult = result
        
        try {
            val mediaProjectionManager = context.getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            val intent = mediaProjectionManager.createScreenCaptureIntent()
            activity.startActivityForResult(intent, SCREEN_CAPTURE_REQUEST_CODE)
            Log.i(TAG, "Started screen capture permission request")
        } catch (e: Exception) {
            isRequestingPermission = false
            pendingResult = null
            result.error("PERMISSION_ERROR", "Failed to start permission request: ${e.message}", null)
        }
    }
    
    /**
     * 开始屏幕推流
     */
    private fun startScreenStreaming(
        rtmpUrl: String,
        width: Int,
        height: Int,
        frameRate: Int,
        bitrate: Int,
        enablePip: Boolean,
        pipPosition: String,
        result: Result
    ) {
        if (isRequestingPermission) {
            result.error("PERMISSION_PENDING", "Permission request already in progress", null)
            return
        }
        
        val activity = this.activity ?: run {
            result.error("NO_ACTIVITY", "Activity not available", null)
            return
        }
        
        // 保存参数，等待权限授予后使用
        pendingRtmpUrl = rtmpUrl
        pendingWidth = width
        pendingHeight = height
        pendingFrameRate = frameRate
        pendingBitrate = bitrate
        pendingEnablePip = enablePip
        pendingPipPosition = pipPosition
        pendingResult = result
        isRequestingPermission = true
        
        try {
            val mediaProjectionManager = context.getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            val intent = mediaProjectionManager.createScreenCaptureIntent()
            activity.startActivityForResult(intent, SCREEN_CAPTURE_REQUEST_CODE)
            Log.i(TAG, "Started screen streaming permission request: $rtmpUrl")
        } catch (e: Exception) {
            isRequestingPermission = false
            pendingResult = null
            result.error("PERMISSION_ERROR", "Failed to start permission request: ${e.message}", null)
        }
    }
    
    /**
     * 处理权限请求结果
     * 需要在 MainActivity.onActivityResult 中调用此方法
     */
    fun handleActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != SCREEN_CAPTURE_REQUEST_CODE) return
        
        isRequestingPermission = false
        
        if (resultCode != Activity.RESULT_OK || data == null) {
            pendingResult?.error("PERMISSION_DENIED", "Screen capture permission denied", null)
            pendingResult = null
            Log.e(TAG, "Screen capture permission denied")
            return
        }
        
        try {
            // 获取 MediaProjection
            val mediaProjectionManager = context.getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            val mediaProjection = mediaProjectionManager.getMediaProjection(Activity.RESULT_OK, data)
            
            // 如果有待处理的推流请求，开始推流
            if (pendingRtmpUrl.isNotEmpty()) {
                mediaProjection?.let { startStreamingInternal(it) }
                Log.i(TAG, "Screen streaming started")
            } else {
                // 只是屏幕采集，不推流
                Log.i(TAG, "Screen capture started (no streaming)")
            }
            
            pendingResult?.success(true)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to handle activity result: ${e.message}")
            pendingResult?.error("HANDLE_ERROR", "Failed to handle permission result: ${e.message}", null)
        } finally {
            pendingResult = null
            pendingRtmpUrl = ""
        }
    }
    
    /**
     * 内部方法：开始推流
     */
    private fun startStreamingInternal(mediaProjection: MediaProjection) {
        try {
            screenStreamManager = ScreenStreamManager(context, object : ScreenStreamManager.StreamCallback {
                override fun onFrameAvailable(frameData: ByteArray) {
                    // 关键帧回调 - 暂不通过 MethodChannel 传输（性能考虑）
                    // Flutter 端通过 getStreamFilePath 获取 H.264 文件直接推流
                }
                override fun onStreamStarted() {
                    Log.i(TAG, "Native stream capture started")
                    // 通知 Flutter 可以开始推流
                    activity?.runOnUiThread {
                        channel.invokeMethod("onStreamReady", getStreamParams())
                    }
                }
                override fun onStreamStopped() {
                    Log.i(TAG, "Native stream capture stopped")
                }
                override fun onError(message: String) {
                    Log.e(TAG, "Stream error: $message")
                    activity?.runOnUiThread {
                        channel.invokeMethod("onStreamError", message)
                    }
                }
            })
            screenStreamManager?.updatePipConfig(pendingEnablePip, pendingPipPosition)
            // 先设置 MediaProjection
            screenStreamManager?.setMediaProjection(mediaProjection)
            // 再启动推流（编码器+VirtualDisplay）
            screenStreamManager?.startStreaming(
                pendingRtmpUrl, pendingWidth, pendingHeight,
                pendingFrameRate, pendingBitrate)
            Log.i(TAG, "ScreenStreamManager started")
        } catch (e: Exception) {
            Log.e(TAG, "Failed to start streaming: ${e.message}")
        }
    }

    private fun getStreamParams(): Map<String, Any?> {
        return mapOf(
            "h264FilePath" to (screenStreamManager?.getH264FilePath() ?: ""),
            "width" to pendingWidth,
            "height" to pendingHeight,
            "rtmpUrl" to pendingRtmpUrl,
            "frameRate" to pendingFrameRate,
            "bitrate" to pendingBitrate
        )
    }
    
    /**
     * 内部方法：停止推流
     */
    private fun stopStreamingInternal() {
        try {
            screenStreamManager?.stopStreaming()
            screenStreamManager = null
            Log.i(TAG, "Screen streaming stopped")
        } catch (e: Exception) {
            Log.e(TAG, "Failed to stop streaming: ${e.message}")
        }
    }
    
    /**
     * 内部方法：停止采集
     */
    private fun stopCaptureInternal() {
        stopStreamingInternal()
        Log.i(TAG, "Screen capture stopped")
    }
    
    /**
     * 捕获当前帧
     */
    private fun captureFrame(result: Result) {
        // TODO: 实现帧捕获
        result.success(null)
    }
    
    /**
     * 获取显示设备列表
     */
    private fun getDisplayList(): List<Map<String, Any>> {
        val displays = mutableListOf<Map<String, Any>>()
        val windowManager = context.getSystemService(Context.WINDOW_SERVICE) as android.view.WindowManager
        val metrics = android.util.DisplayMetrics()
        
        @Suppress("DEPRECATION")
        windowManager.defaultDisplay.getRealMetrics(metrics)
        
        displays.add(
            mapOf(
                "id" to "0",
                "name" to "主屏幕",
                "width" to metrics.widthPixels,
                "height" to metrics.heightPixels,
                "isPrimary" to true
            )
        )
        
        return displays
    }
}
