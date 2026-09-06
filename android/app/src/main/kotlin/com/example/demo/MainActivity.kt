package com.example.demo

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import androidx.annotation.NonNull

import android.content.Intent
import android.media.projection.MediaProjectionManager
import android.content.Context

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.example.demo/audio_mix"
    private val REQUEST_MEDIA_PROJECTION = 1001
    
    // 混音参数
    private var micVolume: Float = 1.0f
    private var gameVolume: Float = 1.0f
    private var sfxVolume: Float = 1.0f
    private var isSystemCaptureEnabled: Boolean = false

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        // 自定义插件手动注册（非 pub.dev 插件，GeneratedPluginRegistrant 不会自动注册）
        flutterEngine.plugins.add(ScreenCapturePlugin())

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "setVolumes" -> {
                    micVolume = (call.argument<Double>("mic") ?: 1.0).toFloat()
                    gameVolume = (call.argument<Double>("game") ?: 1.0).toFloat()
                    sfxVolume = (call.argument<Double>("sfx") ?: 1.0).toFloat()
                    result.success(null)
                }
                "toggleSystemAudio" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    if (enabled && !isSystemCaptureEnabled) {
                        startSystemCapture()
                    }
                    isSystemCaptureEnabled = enabled
                    result.success(null)
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    private fun startSystemCapture() {
        val mediaProjectionManager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        startActivityForResult(mediaProjectionManager.createScreenCaptureIntent(), REQUEST_MEDIA_PROJECTION)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        
        // 转发给 ScreenCapturePlugin 处理屏幕采集权限结果
        com.example.demo.ScreenCapturePlugin.instance?.handleActivityResult(requestCode, resultCode, data)
        
        if (requestCode == REQUEST_MEDIA_PROJECTION) {
            if (resultCode == RESULT_OK && data != null) {
                // 这里应将 data 传给后台 Service 进行 AudioPlaybackCapture 采集
                // 具体的采集逻辑通常在 Foreground Service 中实现以保证后台运行
            }
        }
    }

    /**
     * 核心混音算法示例 (PCM 16-bit)
     * 将多个音频源的缓冲区混合
     */
    private fun mixPCMBuffers(micBuf: ShortArray, gameBuf: ShortArray, sfxBuf: ShortArray, outputBuf: ShortArray) {
        for (i in outputBuf.indices) {
            // 线性加权混合
            var mixed: Int = (micBuf[i] * micVolume).toInt() +
                           (gameBuf[i] * gameVolume).toInt() +
                           (sfxBuf[i] * sfxVolume).toInt()
            
            // 防止溢出 (Clipping)
            if (mixed > 32767) mixed = 32767
            if (mixed < -32768) mixed = -32768
            
            outputBuf[i] = mixed.toShort()
        }
    }
}
