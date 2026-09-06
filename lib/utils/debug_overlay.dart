import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 手机端调试日志服务
/// 收集 [debugPrint]/[FlutterError]/原生异常 并在手机上以弹窗展示
class DebugLogService {
  static final DebugLogService _instance = DebugLogService._();
  factory DebugLogService() => _instance;
  DebugLogService._();

  /// 日志缓冲区（最多保留最近 200 条）
  final List<LogEntry> _logs = [];
  static const int _maxLogs = 200;

  /// 是否已初始化
  bool _initialized = false;

  /// 原始 debugPrint 函数（用于恢复）
  void Function(String? message, {int? wrapWidth})? _originalDebugPrint;

  /// 获取当前日志列表
  List<LogEntry> get logs => List.unmodifiable(_logs);

  /// 初始化：劫持 debugPrint 和 FlutterError
  void initialize() {
    if (_initialized) return;
    _initialized = true;

    // 记录 app 启动
    _addLog(LogLevel.info, '🚀 DebugLogService 已初始化', 'system');

    // 劫持 debugPrint
    _originalDebugPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      _addLog(LogLevel.debug, message ?? '', 'debugPrint');
      _originalDebugPrint?.call(message, wrapWidth: wrapWidth);
    };

    // 劫持 FlutterError.onError
    final originalOnError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      final msg = '${details.exception}\n${details.stack}';
      _addLog(LogLevel.error, msg, 'FlutterError');
      // 调用原始 handler
      originalOnError?.call(details);
    };

    // 劫持 PlatformDispatcher 的 onError
    final originalPlatformError = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      _addLog(LogLevel.error, '$error\n$stack', 'Platform');
      return originalPlatformError?.call(error, stack) ?? false;
    };
  }

  /// 添加一条外部日志
  void log(LogLevel level, String message, {String source = 'app'}) {
    _addLog(level, message, source);
  }

  /// 添加快捷方法
  void info(String msg, {String source = 'app'}) => log(LogLevel.info, msg, source: source);
  void warn(String msg, {String source = 'app'}) => log(LogLevel.warning, msg, source: source);
  void error(String msg, {String source = 'app'}) => log(LogLevel.error, msg, source: source);

  void _addLog(LogLevel level, String message, String source) {
    _logs.add(LogEntry(
      level: level,
      message: message,
      source: source,
      timestamp: DateTime.now(),
    ));
    if (_logs.length > _maxLogs) {
      _logs.removeAt(0);
    }
  }

  /// 显示调试日志弹窗（从任何 context 调用）
  static void showLogDialog(BuildContext context) {
    final logs = _instance._logs.toList();
    final errorCount = logs.where((l) => l.level == LogLevel.error).length;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.bug_report, color: Colors.orange),
            const SizedBox(width: 8),
            Text('Debug 日志 (${logs.length}条)'),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          height: MediaQuery.of(ctx).size.height * 0.6,
          child: logs.isEmpty
              ? const Center(child: Text('暂无日志'))
              : ListView.builder(
                  itemCount: logs.length,
                  itemBuilder: (_, i) {
                    final log = logs[i];
                    final time =
                        '${log.timestamp.hour.toString().padLeft(2, '0')}:'
                        '${log.timestamp.minute.toString().padLeft(2, '0')}:'
                        '${log.timestamp.second.toString().padLeft(2, '0')}';
                    return Container(
                      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                      decoration: BoxDecoration(
                        color: _levelColor(log.level).withAlpha(26),
                        border: Border(
                          bottom: BorderSide(color: Colors.grey.shade200, width: 0.5),
                        ),
                      ),
                      child: Text(
                        '[$time][${log.source}] ${log.message}',
                        style: TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                          color: _levelColor(log.level),
                        ),
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              _instance._logs.clear();
              Navigator.of(ctx).pop();
            },
            child: const Text('清空日志'),
          ),
          TextButton(
            onPressed: () => _copyLogsToClipboard(ctx, logs),
            child: const Text('复制日志'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  static void _copyLogsToClipboard(BuildContext context, List<LogEntry> logs) {
    final sb = StringBuffer();
    for (final log in logs) {
      final time = '${log.timestamp.hour.toString().padLeft(2, '0')}:'
          '${log.timestamp.minute.toString().padLeft(2, '0')}:'
          '${log.timestamp.second.toString().padLeft(2, '0')}';
      sb.writeln('[$time][${log.source}][${log.level.name}] ${log.message}');
    }
    // ignore: deprecated_member_use
    Clipboard.setData(ClipboardData(text: sb.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('日志已复制到剪贴板'), duration: Duration(seconds: 2)),
    );
  }

  static Color _levelColor(LogLevel level) {
    switch (level) {
      case LogLevel.debug:
        return Colors.grey.shade600;
      case LogLevel.info:
        return Colors.blue.shade700;
      case LogLevel.warning:
        return Colors.orange.shade700;
      case LogLevel.error:
        return Colors.red.shade700;
    }
  }
}

/// 日志级别
enum LogLevel {
  debug,
  info,
  warning,
  error,
}

/// 单条日志
class LogEntry {
  final LogLevel level;
  final String message;
  final String source;
  final DateTime timestamp;

  LogEntry({
    required this.level,
    required this.message,
    required this.source,
    required this.timestamp,
  });
}

/// 可点击的 Debug 浮动入口按钮
/// 任意页面嵌入后，长按即可显示日志弹窗
class DebugFloatingEntry extends StatelessWidget {
  final Widget child;

  const DebugFloatingEntry({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPress: () => DebugLogService.showLogDialog(context),
      child: child,
    );
  }
}
