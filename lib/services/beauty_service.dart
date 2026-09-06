import 'package:flutter/foundation.dart';

/// 美颜参数配置
class BeautyParams {
  /// 磨皮强度 (0.0 - 1.0)
  double smooth;

  /// 美白强度 (0.0 - 1.0)
  double whiten;

  /// 瘦脸强度 (0.0 - 1.0)
  double thinFace;

  /// 大眼强度 (0.0 - 1.0)
  double bigEye;

  /// 红润强度 (0.0 - 1.0)
  double ruddy;

  /// 对比度 (-1.0 - 1.0)
  double contrast;

  /// 亮度 (-1.0 - 1.0)
  double brightness;

  /// 饱和度 (-1.0 - 1.0)
  double saturation;

  /// 色温 (-1.0 - 1.0), 负值偏冷, 正值偏暖
  double temperature;

  BeautyParams({
    this.smooth = 0.3,
    this.whiten = 0.2,
    this.thinFace = 0.0,
    this.bigEye = 0.0,
    this.ruddy = 0.1,
    this.contrast = 0.0,
    this.brightness = 0.05,
    this.saturation = 0.1,
    this.temperature = 0.0,
  });

  /// 是否有任何美颜效果启用
  bool get isEnabled => smooth > 0 || whiten > 0 || thinFace > 0 ||
      bigEye > 0 || ruddy > 0 || contrast != 0 || brightness != 0 ||
      saturation != 0 || temperature != 0;

  /// 重置所有参数
  void reset() {
    smooth = 0.0;
    whiten = 0.0;
    thinFace = 0.0;
    bigEye = 0.0;
    ruddy = 0.0;
    contrast = 0.0;
    brightness = 0.0;
    saturation = 0.0;
    temperature = 0.0;
  }

  /// 复制
  BeautyParams copyWith({
    double? smooth,
    double? whiten,
    double? thinFace,
    double? bigEye,
    double? ruddy,
    double? contrast,
    double? brightness,
    double? saturation,
    double? temperature,
  }) {
    return BeautyParams(
      smooth: smooth ?? this.smooth,
      whiten: whiten ?? this.whiten,
      thinFace: thinFace ?? this.thinFace,
      bigEye: bigEye ?? this.bigEye,
      ruddy: ruddy ?? this.ruddy,
      contrast: contrast ?? this.contrast,
      brightness: brightness ?? this.brightness,
      saturation: saturation ?? this.saturation,
      temperature: temperature ?? this.temperature,
    );
  }

  Map<String, dynamic> toJson() => {
    'smooth': smooth,
    'whiten': whiten,
    'thinFace': thinFace,
    'bigEye': bigEye,
    'ruddy': ruddy,
    'contrast': contrast,
    'brightness': brightness,
    'saturation': saturation,
    'temperature': temperature,
  };
}

/// 美颜预设
class BeautyPreset {
  final String name;
  final String description;
  final BeautyParams params;
  final String icon;

  const BeautyPreset({
    required this.name,
    required this.description,
    required this.params,
    required this.icon,
  });

  /// 内置预设列表
  static final List<BeautyPreset> presets = [
    BeautyPreset(
      name: '自然',
      description: '轻度美颜，保持自然',
      params: BeautyParams(
        smooth: 0.2,
        whiten: 0.1,
        brightness: 0.03,
        saturation: 0.05,
      ),
      icon: '🌿',
    ),
    BeautyPreset(
      name: '清新',
      description: '清新透亮',
      params: BeautyParams(
        smooth: 0.4,
        whiten: 0.3,
        ruddy: 0.2,
        brightness: 0.08,
        saturation: 0.15,
        temperature: 0.1,
      ),
      icon: '✨',
    ),
    BeautyPreset(
      name: '网红',
      description: '精致美颜',
      params: BeautyParams(
        smooth: 0.6,
        whiten: 0.4,
        thinFace: 0.3,
        bigEye: 0.2,
        ruddy: 0.3,
        brightness: 0.1,
        saturation: 0.2,
      ),
      icon: '💎',
    ),
    BeautyPreset(
      name: '冷白皮',
      description: '清冷白皙',
      params: BeautyParams(
        smooth: 0.5,
        whiten: 0.5,
        contrast: 0.05,
        brightness: 0.12,
        saturation: -0.1,
        temperature: -0.2,
      ),
      icon: '❄️',
    ),
    BeautyPreset(
      name: '暖阳',
      description: '温暖柔和',
      params: BeautyParams(
        smooth: 0.3,
        whiten: 0.2,
        ruddy: 0.3,
        brightness: 0.08,
        saturation: 0.1,
        temperature: 0.3,
      ),
      icon: '☀️',
    ),
  ];
}

/// 美颜服务
///
/// 基础美颜实现，提供：
/// - 亮度/对比度/饱和度/色温调节 (适用于 RTMP 推流 FFmpeg 滤镜)
/// - 磨皮/美白/瘦脸/大眼参数管理 (适用于原生平台实现)
/// - 预设方案快速切换
///
/// 注意：磨皮/瘦脸/大眼需要原生平台支持（iOS: CoreImage / Metal, Android: GPUImage）
/// 亮度/对比度等参数可直接通过 FFmpeg 滤镜在推流时应用
class BeautyService {
  BeautyParams _params = BeautyParams();
  bool _isEnabled = false;
  BeautyPreset? _currentPreset;

  // 回调
  Function(BeautyParams params)? onParamsChanged;

  /// 当前美颜参数
  BeautyParams get params => _params;
  bool get isEnabled => _isEnabled;
  BeautyPreset? get currentPreset => _currentPreset;

  /// 开启美颜
  void enable() {
    _isEnabled = true;
    debugPrint('美颜已开启');
  }

  /// 关闭美颜
  void disable() {
    _isEnabled = false;
    debugPrint('美颜已关闭');
  }

  /// 切换美颜开关
  void toggle() {
    _isEnabled = !_isEnabled;
    debugPrint('美颜 ${_isEnabled ? '已开启' : '已关闭'}');
  }

  /// 更新美颜参数
  void updateParams(BeautyParams newParams) {
    _params = newParams;
    _currentPreset = null; // 自定义修改后取消预设标记
    onParamsChanged?.call(_params);
    debugPrint('美颜参数已更新: smooth=${_params.smooth}, whiten=${_params.whiten}');
  }

  /// 应用预设
  void applyPreset(BeautyPreset preset) {
    _params = preset.params.copyWith();
    _currentPreset = preset;
    enable();
    onParamsChanged?.call(_params);
    debugPrint('已应用美颜预设: ${preset.name}');
  }

  /// 重置美颜参数
  void reset() {
    _params.reset();
    _currentPreset = null;
    onParamsChanged?.call(_params);
    debugPrint('美颜参数已重置');
  }

  /// 单独设置磨皮
  void setSmooth(double value) {
    _params.smooth = value.clamp(0.0, 1.0);
    _currentPreset = null;
    onParamsChanged?.call(_params);
  }

  /// 单独设置美白
  void setWhiten(double value) {
    _params.whiten = value.clamp(0.0, 1.0);
    _currentPreset = null;
    onParamsChanged?.call(_params);
  }

  /// 单独设置瘦脸
  void setThinFace(double value) {
    _params.thinFace = value.clamp(0.0, 1.0);
    _currentPreset = null;
    onParamsChanged?.call(_params);
  }

  /// 单独设置大眼
  void setBigEye(double value) {
    _params.bigEye = value.clamp(0.0, 1.0);
    _currentPreset = null;
    onParamsChanged?.call(_params);
  }

  /// 单独设置亮度
  void setBrightness(double value) {
    _params.brightness = value.clamp(-1.0, 1.0);
    _currentPreset = null;
    onParamsChanged?.call(_params);
  }

  /// 单独设置对比度
  void setContrast(double value) {
    _params.contrast = value.clamp(-1.0, 1.0);
    _currentPreset = null;
    onParamsChanged?.call(_params);
  }

  /// 单独设置饱和度
  void setSaturation(double value) {
    _params.saturation = value.clamp(-1.0, 1.0);
    _currentPreset = null;
    onParamsChanged?.call(_params);
  }

  /// 单独设置色温
  void setTemperature(double value) {
    _params.temperature = value.clamp(-1.0, 1.0);
    _currentPreset = null;
    onParamsChanged?.call(_params);
  }

  /// 生成 FFmpeg 滤镜字符串 (用于 RTMP 推流)
  ///
  /// 生成如: eq=brightness=0.05:contrast=1.1:saturation=1.1
  /// 注意：FFmpeg eq 滤镜中 brightness 范围 -1.0 ~ 1.0
  ///        contrast 和 saturation 是乘数 (1.0 = 原始)
  String buildFFmpegFilter() {
    if (!_isEnabled || !_params.isEnabled) return '';

    final parts = <String>[];

    // 亮度
    if (_params.brightness != 0) {
      parts.add('brightness=${_params.brightness.toStringAsFixed(3)}');
    }

    // 对比度 (转换为乘数)
    if (_params.contrast != 0) {
      final contrastMul = 1.0 + _params.contrast;
      parts.add('contrast=${contrastMul.toStringAsFixed(3)}');
    }

    // 饱和度 (转换为乘数)
    if (_params.saturation != 0) {
      final satMul = 1.0 + _params.saturation;
      parts.add('saturation=${satMul.toStringAsFixed(3)}');
    }

    // 色温通过色平衡近似
    if (_params.temperature != 0) {
      // 正温度：增红减蓝; 负温度：增蓝减红
      final rb = _params.temperature * 0.1;
      final bb = -_params.temperature * 0.1;
      parts.add('colorbalance=rs=${rb.toStringAsFixed(3)}:bs=${bb.toStringAsFixed(3)}');
    }

    if (parts.isEmpty) return '';

    // 组合 eq 滤镜参数和 colorbalance 滤镜
    final eqParts = parts.where((p) => !p.startsWith('colorbalance')).toList();
    final cbParts = parts.where((p) => p.startsWith('colorbalance')).toList();

    final filters = <String>[];
    if (eqParts.isNotEmpty) {
      filters.add('eq=${eqParts.join(':')}');
    }
    filters.addAll(cbParts);

    return filters.join(',');
  }

  /// 生成 Camera 滤镜描述 (用于预览层)
  ///
  /// 返回 Flutter Camera plugin 支持的曝光/亮度补偿提示
  /// 实际 GPU 滤镜效果需要原生平台实现
  Map<String, double> buildCameraExposureParams() {
    if (!_isEnabled) return {};

    return {
      'exposureOffset': _params.brightness,
    };
  }

  /// 销毁
  void dispose() {
    _params.reset();
    _currentPreset = null;
    onParamsChanged = null;
  }
}
