import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'utils/debug_overlay.dart';
import 'views/splash/splash_view.dart';

void main() async {
  try {
    WidgetsFlutterBinding.ensureInitialized();

    // 初始化手机端 Debug 日志服务（劫持 debugPrint + FlutterError 捕获）
    DebugLogService().initialize();
    debugPrint('📱 App 启动中...');

    // 设置系统UI (系统状态栏将在开屏页内完成设置)
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
    );

    runApp(
      const ProviderScope(
        child: MyApp(),
      ),
    );
  } catch (e, stackTrace) {
    debugPrint('❌ App 启动失败: $e');
    debugPrint('$stackTrace');
    rethrow;
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Game Voice Live',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
      ),
      home: const SplashView(),
    );
  }
}
