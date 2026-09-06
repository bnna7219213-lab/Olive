import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// 混音与音效服务 - 整合原生 Channel 实现 PCM 级别混音
class MixingService {
  final AudioPlayer _player = AudioPlayer();
  static const MethodChannel _nativeMixChannel = MethodChannel('com.example.demo/audio_mix');

  Future<void> init() async {
    // audioplayers 无需显式 openPlayer
    _player.onPlayerComplete.listen((_) {
      print('SFX finished');
    });
  }

  /// 播放音效 (如掌声、笑声)
  Future<void> playSfx(String assetPath) async {
    // 支持 asset:// 和 file:// 协议
    if (assetPath.startsWith('assets/')) {
      await _player.play(AssetSource(assetPath.replaceFirst('assets/', '')));
    } else {
      await _player.play(DeviceFileSource(assetPath));
    }
  }

  /// 设置原生层混音参数 (麦克风 vs 游戏音 vs 音效)
  /// [micVolume] 0.0 - 1.0
  /// [gameVolume] 0.0 - 1.0
  /// [sfxVolume] 0.0 - 1.0
  Future<void> setMixVolumes({
    required double micVolume,
    required double gameVolume,
    required double sfxVolume,
  }) async {
    try {
      await _nativeMixChannel.invokeMethod('setVolumes', {
        'mic': micVolume,
        'game': gameVolume,
        'sfx': sfxVolume,
      });
    } on PlatformException catch (e) {
      print("原生混音配置失败: ${e.message}");
    }
  }

  /// 开启/关闭系统内部音频捕获 (Android 10+ 支持)
  Future<void> toggleSystemAudioCapture(bool enabled) async {
    try {
      await _nativeMixChannel.invokeMethod('toggleSystemAudio', {'enabled': enabled});
    } on PlatformException catch (e) {
      print("系统音频捕获切换失败: ${e.message}");
    }
  }

  void dispose() {
    _player.dispose();
  }
}

