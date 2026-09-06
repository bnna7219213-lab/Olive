import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../home/home_view.dart';
import '../../services/background_service.dart';

/// 开屏页面 - 显示 Olive 动画 Logo 并初始化应用
class SplashView extends StatefulWidget {
  const SplashView({super.key});

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView>
    with TickerProviderStateMixin {
  late final AnimationController _scaleController;
  late final Animation<double> _scaleAnimation;
  late final AnimationController _fadeController;
  late final Animation<double> _fadeAnimation;
  late final AnimationController _glowController;
  late final Animation<double> _glowAnimation;
  final DateTime _startTime = DateTime.now();
  String _statusText = '';

  @override
  void initState() {
    super.initState();

    // Logo 缩放动画 (从 0.3 弹到 1.0)
    _scaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _scaleAnimation = CurvedAnimation(
      parent: _scaleController,
      curve: const ElasticOutCurve(0.6),
    );

    // Logo 淡入动画
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeIn,
    );

    // 辉光脉冲动画 (呼吸灯效果)
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
    _glowAnimation = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(parent: _glowController, curve: Curves.easeInOut),
    );

    // 启动动画序列
    _startAnimationSequence();
  }

  Future<void> _startAnimationSequence() async {
    // 1. Logo 弹出动画
    _scaleController.forward();
    _fadeController.forward();
    _glowController.repeat(reverse: true);

    // 2. 延迟后开始初始化 (让动画先展示一会儿)
    await Future.delayed(const Duration(milliseconds: 600));
    await _initializeApp();
  }

  Future<void> _initializeApp() async {
    setState(() => _statusText = '初始化...');

    try {
      // 初始化 Hive
      await Hive.initFlutter();

      // 请求权限
      setState(() => _statusText = '请求权限...');
      await [
        Permission.microphone,
        Permission.camera,
        Permission.notification,
      ].request();

      // 初始化后台保活
      setState(() => _statusText = '准备就绪...');
      BackgroundService.init();

      // 设置系统UI
      SystemChrome.setSystemUIOverlayStyle(
        const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
        ),
      );

      // 确保动画展示至少 2.5 秒
      final elapsed = DateTime.now().difference(_startTime);
      const minDuration = Duration(milliseconds: 2500);
      if (elapsed < minDuration) {
        await Future.delayed(minDuration - elapsed);
      }

      if (mounted) {
        _navigateToHome();
      }
    } catch (e, stackTrace) {
      debugPrint('❌ 初始化失败: $e');
      debugPrint('$stackTrace');
      if (mounted) {
        _navigateToHome();
      }
    }
  }

  void _navigateToHome() {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const HomeView(),
        transitionsBuilder:
            (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: Tween<double>(begin: 0.0, end: 1.0)
                .animate(animation),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 500),
      ),
    );
  }

  @override
  void dispose() {
    _scaleController.dispose();
    _fadeController.dispose();
    _glowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1A1A2E),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 辉光背景
            AnimatedBuilder(
              animation: _glowAnimation,
              builder: (context, child) {
                return Container(
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.deepPurple
                            .withValues(alpha: 0.4 * _glowAnimation.value),
                        blurRadius: 60 * _glowAnimation.value,
                        spreadRadius: 20 * _glowAnimation.value,
                      ),
                    ],
                  ),
                  child: child,
                );
              },
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: ScaleTransition(
                  scale: _scaleAnimation,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(40),
                    child: Image.asset(
                      'assets/images/OliveLogo.png',
                      width: 160,
                      height: 160,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 40),
            // 标题文字
            FadeTransition(
              opacity: _fadeAnimation,
              child: const Text(
                'Olive',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 4,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '语音 · 游戏 · 直播',
              style: TextStyle(
                fontSize: 14,
                color: Colors.white.withValues(alpha: 0.6),
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 60),
            // 加载状态
            if (_statusText.isNotEmpty)
              AnimatedOpacity(
                opacity: 1.0,
                duration: const Duration(milliseconds: 300),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Colors.deepPurple.shade200,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      _statusText,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.white.withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
