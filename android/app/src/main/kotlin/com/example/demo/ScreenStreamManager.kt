package com.example.demo

import android.content.Context
import android.media.MediaCodec
import android.media.MediaCodec.BufferInfo
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.projection.MediaProjection
import android.util.Log
import java.io.File
import java.io.FileOutputStream

/**
 * 屏幕推流管理器
 *
 * 架构:
 * MediaProjection -> VirtualDisplay -> MediaCodec (H.264) -> File -> [Flutter端推流]
 *
 * 启动时序:
 * 1. setMediaProjection() -> 保存 MediaProjection
 * 2. startStreaming() -> 创建编码器 + VirtualDisplay + 编码线程
 * 3. 编码线程将 H.264 帧写入文件，通过 StreamCallback 通知 Flutter
 */
class ScreenStreamManager(
    private val context: Context,
    private val callback: StreamCallback? = null
) {
    companion object {
        private const val TAG = "ScreenStreamManager"
        private const val TIMEOUT_US = 10000L
    }

    interface StreamCallback {
        fun onFrameAvailable(frameData: ByteArray)
        fun onStreamStarted()
        fun onStreamStopped()
        fun onError(message: String)
    }

    private var mediaProjection: MediaProjection? = null
    private var virtualDisplay: android.hardware.display.VirtualDisplay? = null
    private var videoEncoder: MediaCodec? = null

    private var isStreaming = false
    private var encodeThread: Thread? = null

    // 视频配置
    private var videoWidth = 1280
    private var videoHeight = 720
    private var videoFps = 30
    private var videoBitrate = 2500000

    // H.264 输出文件
    private var h264File: File? = null
    private var h264OutputStream: FileOutputStream? = null

    // 画中画
    var pipConfig: PipConfig = PipConfig()

    /**
     * 设置 MediaProjection
     */
    fun setMediaProjection(mediaProjection: MediaProjection) {
        this.mediaProjection = mediaProjection
        Log.i(TAG, "MediaProjection 已保存")
    }

    /**
     * 开始推流（创建编码器+VirtualDisplay+编码线程）
     */
    fun startStreaming(rtmpUrl: String, width: Int, height: Int, frameRate: Int, bitrate: Int) {
        this.videoWidth = width
        this.videoHeight = height
        this.videoFps = frameRate
        this.videoBitrate = bitrate

        try {
            // 1. 创建编码器
            val encoder = MediaCodec.createEncoderByType("video/avc")
            val format = MediaFormat.createVideoFormat("video/avc", width, height)
            format.setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
            format.setInteger(MediaFormat.KEY_BIT_RATE, bitrate)
            format.setInteger(MediaFormat.KEY_FRAME_RATE, frameRate)
            format.setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
            encoder.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)

            val inputSurface = encoder.createInputSurface()
            encoder.start()
            videoEncoder = encoder

            // 2. 创建 VirtualDisplay
            startScreenCaptureWithSurface(inputSurface)

            // 3. 准备 H.264 输出文件
            h264File = File(context.externalCacheDir, "stream_${System.currentTimeMillis()}.h264")
            h264OutputStream = FileOutputStream(h264File!!)

            // 4. 启动编码输出线程
            isStreaming = true
            startEncodeOutputThread()

            callback?.onStreamStarted()
            Log.i(TAG, "推流启动成功: ${width}x${height}@${frameRate}fps")
        } catch (e: Exception) {
            Log.e(TAG, "推流启动失败: ${e.message}")
            callback?.onError("启动推流失败: ${e.message}")
        }
    }

    private fun startScreenCaptureWithSurface(surface: android.view.Surface?) {
        val mp = mediaProjection ?: run {
            Log.e(TAG, "MediaProjection 为 null")
            return
        }

        virtualDisplay = mp.createVirtualDisplay(
            "GameCapture",
            videoWidth, videoHeight,
            context.resources.displayMetrics.densityDpi,
            android.hardware.display.DisplayManager.VIRTUAL_DISPLAY_FLAG_PUBLIC,
            surface, null, null
        )
        Log.i(TAG, "VirtualDisplay 创建完成: ${videoWidth}x$videoHeight")
    }

    private fun startEncodeOutputThread() {
        encodeThread = Thread {
            val encoder = videoEncoder ?: return@Thread
            val bufferInfo = BufferInfo()

            // 发送 SPS/PPS 等编码配置帧
            val format = encoder.outputFormat
            val csd0 = format?.getByteBuffer("csd-0")
            val csd1 = format?.getByteBuffer("csd-1")

            csd0?.let { buf ->
                val bytes = ByteArray(buf.remaining())
                buf.get(bytes)
                callback?.onFrameAvailable(bytes)
            }
            csd1?.let { buf ->
                val bytes = ByteArray(buf.remaining())
                buf.get(bytes)
                callback?.onFrameAvailable(bytes)
            }

            while (isStreaming) {
                try {
                    val index = encoder.dequeueOutputBuffer(bufferInfo, TIMEOUT_US)

                    when {
                        index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                            Log.d(TAG, "编码器输出格式变更")
                        }
                        index >= 0 -> {
                            val outputBuffer = encoder.getOutputBuffer(index)
                            if (outputBuffer != null && bufferInfo.size > 0) {
                                val bytes = ByteArray(bufferInfo.size)
                                outputBuffer.position(bufferInfo.offset)
                                outputBuffer.get(bytes)

                                // 写入文件
                                try {
                                    h264OutputStream?.write(bytes)
                                    h264OutputStream?.flush()
                                } catch (_: Exception) {}

                                // 回调给 Flutter（关键帧回调，减少 MethodChannel 调用量）
                                if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_KEY_FRAME) != 0) {
                                    callback?.onFrameAvailable(bytes)
                                }
                            }
                            encoder.releaseOutputBuffer(index, false)
                        }
                    }
                } catch (e: Exception) {
                    if (isStreaming) {
                        Log.e(TAG, "编码循环错误: ${e.message}")
                    }
                }
            }

            // 清理
            try { h264OutputStream?.close() } catch (_: Exception) {}
            h264OutputStream = null
            callback?.onStreamStopped()
        }
        encodeThread?.start()
    }

    fun updatePipConfig(enabled: Boolean, position: String) {
        pipConfig = PipConfig(
            enabled = enabled,
            position = parsePipPosition(position)
        )
    }

    private fun parsePipPosition(pos: String): PipPosition = when (pos) {
        "topLeft" -> PipPosition.TOP_LEFT
        "bottomLeft" -> PipPosition.BOTTOM_LEFT
        "bottomRight" -> PipPosition.BOTTOM_RIGHT
        else -> PipPosition.TOP_RIGHT
    }

    fun stopStreaming() {
        isStreaming = false
        try { encodeThread?.join(3000) } catch (_: InterruptedException) {}
        encodeThread = null

        try { videoEncoder?.stop(); videoEncoder?.release() } catch (_: Exception) {}
        videoEncoder = null

        try { virtualDisplay?.release() } catch (_: Exception) {}
        virtualDisplay = null

        try { mediaProjection?.stop() } catch (_: Exception) {}
        mediaProjection = null

        try { h264OutputStream?.close() } catch (_: Exception) {}
        h264OutputStream = null

        callback?.onStreamStopped()
        Log.i(TAG, "推流已停止")
    }

    fun getH264FilePath(): String? = h264File?.absolutePath

    data class PipConfig(
        val enabled: Boolean = false,
        val position: PipPosition = PipPosition.TOP_RIGHT,
        val width: Int = 180, val height: Int = 320, val opacity: Float = 1.0f
    )

    enum class PipPosition { TOP_LEFT, TOP_RIGHT, BOTTOM_LEFT, BOTTOM_RIGHT }
}
