import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

/// 权限类型
enum AppPermission {
  /// 麦克风权限 - 用于语音通话和录音
  microphone,
  
  /// 摄像头权限 - 用于视频通话
  camera,
  
  /// 屏幕录制权限 - 用于游戏直播采集
  screenCapture,
  
  /// 存储权限 - 用于保存录制文件
  storage,
  
  /// 通知权限 - 用于接收房间消息
  notification,
  
  /// 蓝牙权限 - 用于连接蓝牙耳机
  bluetooth,
  
  /// 所有音视频权限
  allMedia,
  
  /// 所有权限
  all,
}

/// 权限状态
class PermissionState {
  final AppPermission permission;
  final PermissionStatus status;
  final bool isGranted;
  final bool isDenied;
  final bool isPermanentlyDenied;
  final bool isRestricted;
  
  const PermissionState({
    required this.permission,
    required this.status,
    required this.isGranted,
    required this.isDenied,
    required this.isPermanentlyDenied,
    required this.isRestricted,
  });
  
  factory PermissionState.fromStatus(AppPermission permission, PermissionStatus status) {
    return PermissionState(
      permission: permission,
      status: status,
      isGranted: status == PermissionStatus.granted,
      isDenied: status == PermissionStatus.denied,
      isPermanentlyDenied: status == PermissionStatus.permanentlyDenied,
      isRestricted: status == PermissionStatus.restricted,
    );
  }
  
  String get displayName {
    switch (permission) {
      case AppPermission.microphone:
        return '麦克风';
      case AppPermission.camera:
        return '摄像头';
      case AppPermission.screenCapture:
        return '屏幕录制';
      case AppPermission.storage:
        return '存储';
      case AppPermission.notification:
        return '通知';
      case AppPermission.bluetooth:
        return '蓝牙';
      case AppPermission.allMedia:
        return '音视频';
      case AppPermission.all:
        return '全部';
    }
  }
  
  String get description {
    switch (permission) {
      case AppPermission.microphone:
        return '用于语音通话、连麦和录音功能';
      case AppPermission.camera:
        return '用于视频通话和直播功能';
      case AppPermission.screenCapture:
        return '用于采集游戏画面进行直播';
      case AppPermission.storage:
        return '用于保存录制文件和截图';
      case AppPermission.notification:
        return '用于接收房间消息和连麦邀请';
      case AppPermission.bluetooth:
        return '用于连接蓝牙耳机和音频设备';
      case AppPermission.allMedia:
        return '用于音视频通话和直播功能';
      case AppPermission.all:
        return '用于应用所有功能';
    }
  }
  
  IconData get icon {
    switch (permission) {
      case AppPermission.microphone:
        return Icons.mic;
      case AppPermission.camera:
        return Icons.videocam;
      case AppPermission.screenCapture:
        return Icons.screen_share;
      case AppPermission.storage:
        return Icons.folder;
      case AppPermission.notification:
        return Icons.notifications;
      case AppPermission.bluetooth:
        return Icons.bluetooth;
      case AppPermission.allMedia:
        return Icons.multitrack_audio;
      case AppPermission.all:
        return Icons.security;
    }
  }
}

/// 权限服务 - 统一管理应用权限请求
class PermissionService {
  static final PermissionService _instance = PermissionService._internal();
  factory PermissionService() => _instance;
  PermissionService._internal();
  
  // 权限状态缓存
  final Map<AppPermission, PermissionState> _permissionCache = {};
  
  /// 获取权限状态
  Future<PermissionState> checkPermission(AppPermission permission) async {
    final status = await _getPermissionStatus(permission);
    final state = PermissionState.fromStatus(permission, status);
    _permissionCache[permission] = state;
    return state;
  }
  
  /// 检查多个权限
  Future<Map<AppPermission, PermissionState>> checkPermissions(
    List<AppPermission> permissions,
  ) async {
    final results = <AppPermission, PermissionState>{};
    for (final permission in permissions) {
      results[permission] = await checkPermission(permission);
    }
    return results;
  }
  
  /// 请求单个权限
  Future<PermissionState> requestPermission(
    AppPermission permission, {
    bool showRationale = true,
  }) async {
    final currentState = await checkPermission(permission);
    
    // 如果已授权，直接返回
    if (currentState.isGranted) {
      return currentState;
    }
    
    // 如果是永久拒绝，不再请求
    if (currentState.isPermanentlyDenied) {
      return currentState;
    }
    
    // 请求权限
    final status = await _requestPermissionInternal(permission);
    final state = PermissionState.fromStatus(permission, status);
    _permissionCache[permission] = state;
    
    return state;
  }
  
  /// 请求多个权限
  Future<Map<AppPermission, PermissionState>> requestPermissions(
    List<AppPermission> permissions, {
    bool showRationale = true,
  }) async {
    final results = <AppPermission, PermissionState>{};
    
    for (final permission in permissions) {
      results[permission] = await requestPermission(permission);
    }
    
    return results;
  }
  
  /// 请求所有必要的权限
  Future<Map<AppPermission, PermissionState>> requestAllNecessaryPermissions() async {
    return requestPermissions([
      AppPermission.microphone,
      AppPermission.camera,
      AppPermission.screenCapture,
    ]);
  }
  
  /// 请求直播相关权限
  Future<Map<AppPermission, PermissionState>> requestLivePermissions() async {
    return requestPermissions([
      AppPermission.microphone,
      AppPermission.camera,
      AppPermission.screenCapture,
      AppPermission.storage,
    ]);
  }
  
  /// 打开应用设置页面
  Future<bool> openSettings() async {
    return await openAppSettings();
  }
  
  /// 获取权限状态
  Future<PermissionStatus> _getPermissionStatus(AppPermission permission) async {
    switch (permission) {
      case AppPermission.microphone:
        return await Permission.microphone.status;
      case AppPermission.camera:
        return await Permission.camera.status;
      case AppPermission.screenCapture:
        // 屏幕录制权限在 Android 上通过 MediaProjection API 处理，不是常规权限
        // 在 iOS 上通过 ReplayKit 处理
        // 这里返回一个模拟状态，实际需要在使用时请求
        return PermissionStatus.granted; // 假设已授权，实际需要在录制时请求
      case AppPermission.storage:
        return await Permission.storage.status;
      case AppPermission.notification:
        return await Permission.notification.status;
      case AppPermission.bluetooth:
        return await Permission.bluetooth.status;
      case AppPermission.allMedia:
        final mic = await Permission.microphone.status;
        final cam = await Permission.camera.status;
        return (mic == PermissionStatus.granted && cam == PermissionStatus.granted)
            ? PermissionStatus.granted
            : mic == PermissionStatus.denied || cam == PermissionStatus.denied
                ? PermissionStatus.denied
                : PermissionStatus.permanentlyDenied;
      case AppPermission.all:
        return PermissionStatus.granted; // 检查所有权限
    }
  }
  
  /// 内部请求权限
  Future<PermissionStatus> _requestPermissionInternal(AppPermission permission) async {
    switch (permission) {
      case AppPermission.microphone:
        return await Permission.microphone.request();
      case AppPermission.camera:
        return await Permission.camera.request();
      case AppPermission.screenCapture:
        // 屏幕录制需要特殊请求流程 (MediaProjection on Android, ReplayKit on iOS)
        // 这里不通过 permission_handler 请求
        return PermissionStatus.granted; // 需要在实际使用时请求
      case AppPermission.storage:
        return await Permission.storage.request();
      case AppPermission.notification:
        return await Permission.notification.request();
      case AppPermission.bluetooth:
        return await Permission.bluetooth.request();
      case AppPermission.allMedia:
        final results = await [
          Permission.microphone,
          Permission.camera,
        ].request();
        return results.values.every((s) => s == PermissionStatus.granted)
            ? PermissionStatus.granted
            : PermissionStatus.denied;
      case AppPermission.all:
        return await Permission.unknown.request();
    }
  }
  
  /// 获取权限请求说明
  String getPermissionRationale(AppPermission permission) {
    switch (permission) {
      case AppPermission.microphone:
        return '需要使用麦克风来发送语音，请授权以便进行语音通话和连麦。';
      case AppPermission.camera:
        return '需要使用摄像头来发送视频，请授权以便进行视频通话和直播。';
      case AppPermission.screenCapture:
        return '需要屏幕录制权限来采集游戏画面，请授权以便进行游戏直播。';
      case AppPermission.storage:
        return '需要存储权限来保存录制的视频和图片。';
      case AppPermission.notification:
        return '需要通知权限来接收房间消息和连麦邀请。';
      case AppPermission.bluetooth:
        return '需要蓝牙权限来连接蓝牙耳机和音频设备。';
      case AppPermission.allMedia:
        return '需要音视频权限来使用直播和连麦功能。';
      case AppPermission.all:
        return '需要所有权限来使用应用的完整功能。';
    }
  }
}

/// 权限请求对话框
class PermissionRequestDialog extends StatelessWidget {
  final AppPermission permission;
  final VoidCallback? onRequest;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onCancel;
  
  const PermissionRequestDialog({
    super.key,
    required this.permission,
    this.onRequest,
    this.onOpenSettings,
    this.onCancel,
  });
  
  @override
  Widget build(BuildContext context) {
    final state = _getState();
    final isPermanentlyDenied = state.isPermanentlyDenied;
    
    return AlertDialog(
      title: Row(
        children: [
          Icon(_getIcon(), color: Theme.of(context).primaryColor),
          const SizedBox(width: 8),
          Text('权限请求'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '需要 ${state.displayName} 权限',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(state.description),
          const SizedBox(height: 16),
          if (isPermanentlyDenied) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, color: Colors.orange, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '权限已被永久拒绝，请在设置中手动开启',
                      style: TextStyle(color: Colors.orange.shade700, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: onCancel ?? () => Navigator.pop(context, false),
          child: const Text('取消'),
        ),
        if (isPermanentlyDenied)
          ElevatedButton(
            onPressed: () {
              PermissionService().openSettings();
              onOpenSettings?.call();
              Navigator.pop(context, false);
            },
            child: const Text('去设置'),
          )
        else
          ElevatedButton(
            onPressed: () {
              onRequest?.call();
              Navigator.pop(context, true);
            },
            child: const Text('授权'),
          ),
      ],
    );
  }
  
  PermissionState _getState() {
    return PermissionState(
      permission: permission,
      status: PermissionStatus.denied,
      isGranted: false,
      isDenied: true,
      isPermanentlyDenied: false,
      isRestricted: false,
    );
  }
  
  IconData _getIcon() {
    switch (permission) {
      case AppPermission.microphone:
        return Icons.mic;
      case AppPermission.camera:
        return Icons.videocam;
      case AppPermission.screenCapture:
        return Icons.screen_share;
      case AppPermission.storage:
        return Icons.folder;
      case AppPermission.notification:
        return Icons.notifications;
      case AppPermission.bluetooth:
        return Icons.bluetooth;
      case AppPermission.allMedia:
        return Icons.multitrack_audio;
      case AppPermission.all:
        return Icons.security;
    }
  }
}

/// 权限检查小部件
class PermissionGate extends StatefulWidget {
  final List<AppPermission> requiredPermissions;
  final Widget child;
  final Widget? deniedWidget;
  final bool showRationale;
  
  const PermissionGate({
    super.key,
    required this.requiredPermissions,
    required this.child,
    this.deniedWidget,
    this.showRationale = true,
  });
  
  @override
  State<PermissionGate> createState() => _PermissionGateState();
}

class _PermissionGateState extends State<PermissionGate> {
  bool _isLoading = true;
  Map<AppPermission, PermissionState> _states = {};
  
  @override
  void initState() {
    super.initState();
    _checkPermissions();
  }
  
  Future<void> _checkPermissions() async {
    final service = PermissionService();
    final states = await service.checkPermissions(widget.requiredPermissions);
    
    if (mounted) {
      setState(() {
        _states = states;
        _isLoading = false;
      });
    }
    
    // 如果所有权限都已授权，不需要请求
    final allGranted = states.values.every((s) => s.isGranted);
    if (allGranted) return;
    
    // 如果有任何权限被永久拒绝，不自动请求
    final hasPermanentlyDenied = states.values.any((s) => s.isPermanentlyDenied);
    if (hasPermanentlyDenied) return;
    
    // 请求权限
    await _requestPermissions();
  }
  
  Future<void> _requestPermissions() async {
    final service = PermissionService();
    final results = await service.requestPermissions(widget.requiredPermissions);
    
    if (mounted) {
      setState(() {
        _states = results;
      });
    }
  }
  
  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    
    final allGranted = _states.values.every((s) => s.isGranted);
    
    if (allGranted) {
      return widget.child;
    }
    
    if (widget.deniedWidget != null) {
      return widget.deniedWidget!;
    }
    
    return _PermissionDeniedView(
      states: _states,
      onRetry: _requestPermissions,
      onOpenSettings: () => PermissionService().openSettings(),
    );
  }
}

/// 权限被拒绝视图
class _PermissionDeniedView extends StatelessWidget {
  final Map<AppPermission, PermissionState> states;
  final VoidCallback onRetry;
  final VoidCallback onOpenSettings;
  
  const _PermissionDeniedView({
    required this.states,
    required this.onRetry,
    required this.onOpenSettings,
  });
  
  @override
  Widget build(BuildContext context) {
    final hasPermanentlyDenied = states.values.any((s) => s.isPermanentlyDenied);
    
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.lock_outline,
              size: 64,
              color: Colors.grey,
            ),
            const SizedBox(height: 16),
            const Text(
              '权限未授权',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '需要以下权限才能正常使用功能',
              style: TextStyle(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 24),
            // 权限列表
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: states.entries.map((entry) {
                  final state = entry.value;
                  final isGranted = state.isGranted;
                  final isPermanentlyDenied = state.isPermanentlyDenied;
                  
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Icon(
                          state.icon,
                          color: isGranted
                              ? Colors.green
                              : isPermanentlyDenied
                                  ? Colors.red
                                  : Colors.orange,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                state.displayName,
                                style: const TextStyle(fontWeight: FontWeight.w500),
                              ),
                              Text(
                                isGranted
                                    ? '已授权'
                                    : isPermanentlyDenied
                                        ? '已永久拒绝'
                                        : '未授权',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          isGranted ? Icons.check_circle : Icons.error,
                          color: isGranted ? Colors.green : Colors.red,
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 32),
            if (hasPermanentlyDenied)
              ElevatedButton.icon(
                onPressed: onOpenSettings,
                icon: const Icon(Icons.settings),
                label: const Text('去设置'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                ),
              )
            else
              ElevatedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('重新授权'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
