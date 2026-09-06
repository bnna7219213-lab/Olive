import 'dart:async';
import 'dart:isolate';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:audio_session/audio_session.dart';

/// 后台保活任务处理器
class BackgroundHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, SendPort? sendPort) async {
    print('后台推流服务已启动');
  }

  @override
  void onRepeatEvent(DateTime timestamp, SendPort? sendPort) {
    // 这里可以执行一些周期性的保活检查
  }

  @override
  Future<void> onDestroy(DateTime timestamp, SendPort? sendPort) async {
    print('后台推流服务已停止');
  }
}

class BackgroundService {
  /// 初始化后台服务配置
  static void init() {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'foreground_service',
        channelName: '游戏直播保活服务',
        channelDescription: '确保应用在后台进行语音直播和推流',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
        iconData: const NotificationIconData(
          resType: ResourceType.mipmap,
          resPrefix: ResourcePrefix.ic,
          name: 'launcher',
        ),
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: true,
        playSound: false,
      ),
      foregroundTaskOptions: const ForegroundTaskOptions(
        interval: 5000,
        isOnceEvent: false,
        autoRunOnBoot: true,
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
  }

  /// 启动前台服务
  static Future<void> start() async {
    if (await FlutterForegroundTask.isRunningService) return;

    // 配置音频会话以支持后台采集
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration(
      avAudioSessionCategory: AVAudioSessionCategory.playAndRecord,
      avAudioSessionCategoryOptions: AVAudioSessionCategoryOptions.allowBluetooth,
      avAudioSessionMode: AVAudioSessionMode.videoChat,
      androidAudioAttributes: AndroidAudioAttributes(
        contentType: AndroidAudioContentType.speech,
        usage: AndroidAudioUsage.voiceCommunication,
      ),
      androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
    ));

    await FlutterForegroundTask.startService(
      notificationTitle: '游戏语音房间直播中',
      notificationText: '点击返回房间',
      callback: startCallback,
    );
  }

  /// 停止前台服务
  static Future<void> stop() async {
    await FlutterForegroundTask.stopService();
  }
}

/// 必须是顶级函数
@pragma('vm:entry-point')
void startCallback() {
  FlutterForegroundTask.setTaskHandler(BackgroundHandler());
}
