package com.example.demo

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Intent
import android.os.Build
import android.os.IBinder
import android.util.Log

/**
 * 屏幕采集前台服务 - 保证屏幕采集在应用退到后台时继续运行
 */
class ScreenCaptureForegroundService : Service() {
    companion object {
        private const val TAG = "ScreenCaptureFGService"
        
        const val CHANNEL_ID = "screen_capture_foreground_channel"
        const val NOTIFICATION_ID = 10001
        
        // 用于启动和停止服务的的 Action
        const val ACTION_START = "com.example.demo.SCREEN_CAPTURE_START"
        const val ACTION_STOP = "com.example.demo.SCREEN_CAPTURE_STOP"
    }
    
    private var isRunning = false
    
    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        Log.i(TAG, "Service created")
    }
    
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> {
                if (!isRunning) {
                    startForeground(NOTIFICATION_ID, createNotification("屏幕直播中..."))
                    isRunning = true
                    Log.i(TAG, "Screen capture foreground service started")
                }
            }
            ACTION_STOP -> {
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                isRunning = false
                Log.i(TAG, "Screen capture foreground service stopped")
            }
        }
        return START_STICKY
    }
    
    override fun onBind(intent: Intent?): IBinder? = null
    
    /**
     * 创建通知渠道（Android 8.0+ 需要）
     */
    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "屏幕直播服务",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "屏幕直播前台服务通知"
                setShowBadge(false)
            }
            
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(channel)
            Log.i(TAG, "Notification channel created")
        }
    }
    
    /**
     * 创建前台通知
     */
    private fun createNotification(contentText: String): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            Notification.Builder(this)
        }
        
        return builder
            .setContentTitle("Olive 屏幕直播")
            .setContentText(contentText)
            .setSmallIcon(android.R.drawable.ic_media_play) // 使用系统图标（需要在实际项目中替换为自己的图标）
            .setOngoing(true)
            .setPriority(Notification.PRIORITY_LOW)
            .build()
    }
    
    override fun onDestroy() {
        super.onDestroy()
        isRunning = false
        Log.i(TAG, "Service destroyed")
    }
}
