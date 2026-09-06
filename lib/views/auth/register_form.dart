import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import '../../models/user_model.dart';
import '../../models/region_model.dart';
import '../../services/auth_service.dart';
import '../../services/face_gender_service.dart';
import '../../services/face_liveness_service.dart';
import '../../services/file_upload_service.dart';
import '../../services/permission_service.dart';
import '../../widgets/region_picker.dart';
import '../../utils/debug_overlay.dart';

/// 性别选项
enum GenderOption {
  male('MALE', '男'),
  female('FEMALE', '女'),
  other('OTHER', '其他'),
  preferNotToSay('PREFER_NOT_TO_SAY', '不愿透露');

  final String value;
  final String label;
  const GenderOption(this.value, this.label);

  /// 从检测到的性别创建（自动映射）
  factory GenderOption.fromDetectedGender(DetectedGender? detected) {
    if (detected == null) return GenderOption.preferNotToSay;
    switch (detected) {
      case DetectedGender.male:
        return GenderOption.male;
      case DetectedGender.female:
        return GenderOption.female;
    }
  }
}

/// 注册表单组件（可独立使用或嵌入对话框）
class RegisterForm extends StatefulWidget {
  final VoidCallback? onRegisterSuccess;
  final VoidCallback? onGoToLogin;

  const RegisterForm({
    super.key,
    this.onRegisterSuccess,
    this.onGoToLogin,
  });

  @override
  State<RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends State<RegisterForm> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _nicknameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  GenderOption? _selectedGender;
  GenderOption? _detectedGender; // 自动检测到的性别（用于锁定选项）
  RegionPath? _region; // 注册地区（必填，后续不可更改）
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  // 人脸识别相关状态
  bool _faceDetectionEnabled = true; // 开关，默认开启
  bool _isFaceVerified = false; // 是否已通过人脸验证
  bool _isInitializingCamera = false;
  bool _isDetecting = false;
  String? _detectionError;
  FaceGenderService? _faceGenderService;
  FaceLivenessService? _livenessService;
  FileUploadService? _uploadService;
  CameraController? _cameraController; // 共享的 CameraController

  // 活体检测相关状态
  bool _isLivenessDetecting = false;
  bool _isUploading = false;
  LivenessState _livenessState = LivenessState.idle;
  LivenessActionType? _detectedAction;
  List<String> _capturedImagePaths = [];
  String? _recordedVideoPath;
  double _uploadProgress = 0.0;

  @override
  void initState() {
    super.initState();
    // 如果开关开启，自动初始化摄像头
    if (_faceDetectionEnabled && !_isFaceVerified) {
      _initializeCamera();
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _nicknameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _faceGenderService?.dispose();
    _livenessService?.dispose();
    _uploadService?.dispose();
    // 释放共享 CameraController
    _cameraController?.dispose();
    _cameraController = null;
    super.dispose();
  }

  /// 初始化摄像头
  Future<void> _initializeCamera() async {
    if (_faceGenderService != null || _isInitializingCamera) return;

    setState(() {
      _isInitializingCamera = true;
      _detectionError = null;
    });

    try {
      // 检查摄像头权限
      final permissionService = PermissionService();
      final cameraState = await permissionService.requestPermission(
        AppPermission.camera,
        showRationale: true,
      );

      if (!cameraState.isGranted) {
        debugPrint('❌ 摄像头权限被拒绝');
        DebugLogService().error('摄像头权限被拒绝');
        setState(() {
          _detectionError = '需要摄像头权限才能进行人脸识别';
          _isInitializingCamera = false;
        });
        return;
      }

      // 创建唯一 CameraController，两个服务共享（避免 Android 双 CameraController 冲突）
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw Exception('设备没有可用的摄像头');
      }
      final frontCamera = cameras.firstWhere(
        (cam) => cam.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      _cameraController = CameraController(
        frontCamera,
        ResolutionPreset.high,
        enableAudio: true, // 启用以支持视频录制
        imageFormatGroup: ImageFormatGroup.nv21,
      );
      debugPrint('📷 摄像头初始化中: ResolutionPreset.high, NV21');
      await _cameraController!.initialize();
      debugPrint('✅ 摄像头初始化成功');

      // 初始化人脸识别服务（传入共享 controller）
      _faceGenderService = FaceGenderService();
      await _faceGenderService!.initialize(controller: _cameraController);
      await _faceGenderService!.startPreview();

      // 初始化活体检测服务（传入共享 controller）
      _livenessService = FaceLivenessService();
      await _livenessService!.initialize(controller: _cameraController);
      debugPrint('✅ 人脸识别 + 活体检测服务初始化完成');

      // 初始化文件上传服务（使用后端API基础地址）
      _uploadService = FileUploadService(
        baseUrl: 'http://10.100.102.8:8080', // 根据实际后端地址修改
      );

      setState(() {
        _isInitializingCamera = false;
      });
    } catch (e, stackTrace) {
      debugPrint('❌ 摄像头初始化失败: $e');
      debugPrint('$stackTrace');
      DebugLogService().error('摄像头初始化失败: $e');
      setState(() {
        _detectionError = '摄像头初始化失败: $e';
        _isInitializingCamera = false;
      });
    }
  }

  /// 切换人脸识别开关
  Future<void> _toggleFaceDetection(bool enabled) async {
    setState(() {
      _faceDetectionEnabled = enabled;
    });

    if (enabled) {
      // 开启时初始化摄像头
      await _initializeCamera();
    } else {
      // 关闭时释放资源
      await _faceGenderService?.dispose();
      _faceGenderService = null;
      await _livenessService?.dispose();
      _livenessService = null;
      _uploadService?.dispose();
      // 释放共享 CameraController
      await _cameraController?.dispose();
      _cameraController = null;
      setState(() {
        _isFaceVerified = false;
        _detectedGender = null;
        _isLivenessDetecting = false;
        _livenessState = LivenessState.idle;
      });
    }
  }

  /// 执行人脸性别检测和活体检测
  Future<void> _performFaceDetection() async {
    debugPrint('🎬 开始人脸检测流程...');
    DebugLogService().info('点击开始人脸识别按钮');
    if (_faceGenderService == null || _isDetecting) return;

    setState(() {
      _isDetecting = true;
      _isLivenessDetecting = true;
      _detectionError = null;
    });

    try {
      // 步骤1: 先进行活体检测（摇头/点头）
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('请先进行活体检测：摇头或点头'),
            duration: Duration(seconds: 2),
          ),
        );
      }

      // 启动活体检测
      LivenessResult? livenessResult;
      await _performLivenessDetection((result) {
        livenessResult = result;
      });

      // 检查活体检测结果
      if (livenessResult == null || !livenessResult!.isAlive) {
        setState(() {
          _detectionError = '活体检测失败：${livenessResult?.message ?? "未知错误"}';
          _isDetecting = false;
          _isLivenessDetecting = false;
        });
        return;
      }

      // 步骤2: 活体检测成功，进行性别检测
      final detectedGender = await _faceGenderService!.detectGenderFromFrame();

      if (detectedGender != null) {
        final autoOption = GenderOption.fromDetectedGender(detectedGender);
        setState(() {
          _selectedGender = autoOption;
          _detectedGender = autoOption;
          _isFaceVerified = true;
          _isDetecting = false;
          _isLivenessDetecting = false;
          _detectedAction = livenessResult!.actionType;
          _capturedImagePaths = livenessResult!.capturedImagePaths;
          _recordedVideoPath = livenessResult!.videoPath;
        });

        // 步骤3: 上传图片和视频到服务器
        await _uploadLivenessRecord();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('活体检测成功，性别: ${detectedGender.label}'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } else {
        setState(() {
          _detectionError = '活体检测通过，但未检测到人脸，请确保正对摄像头';
          _isDetecting = false;
          _isLivenessDetecting = false;
        });
      }
    } catch (e, stackTrace) {
      debugPrint('❌ 人脸检测失败: $e');
      debugPrint('$stackTrace');
      DebugLogService().error('_performFaceDetection 异常: $e');
      setState(() {
        _detectionError = '检测失败: $e';
        _isDetecting = false;
        _isLivenessDetecting = false;
      });
    }
  }

  /// 执行活体检测
  Future<void> _performLivenessDetection(
    Function(LivenessResult result) onComplete,
  ) async {
    if (_livenessService == null) {
      onComplete(LivenessResult.failure('活体检测服务未初始化'));
      return;
    }

    try {
      debugPrint('🟢 开始活体检测...');
      // startLivenessDetection 现在返回 Future<LivenessResult>
      final result = await _livenessService!.startLivenessDetection();
      debugPrint('🟢 活体检测完成: alive=${result.isAlive} msg=${result.message}');
      onComplete(result);
    } catch (e, stackTrace) {
      debugPrint('❌ 活体检测异常: $e');
      debugPrint('$stackTrace');
      DebugLogService().error('活体检测异常: $e');
      onComplete(LivenessResult.failure('活体检测异常: $e'));
    }
  }

  /// 上传活体检测记录到服务器
  Future<void> _uploadLivenessRecord() async {
    if (_uploadService == null) {
      setState(() {
        _detectionError = '上传服务未初始化，无法保存记录';
      });
      return;
    }

    if (_capturedImagePaths.isEmpty && _recordedVideoPath == null) {
      return; // 没有可上传的文件
    }

    setState(() {
      _isUploading = true;
      _uploadProgress = 0.0;
    });

    try {
      final actionType = _detectedAction?.value ?? 'unknown';

      final result = await _uploadService!.uploadLivenessRecord(
        imagePaths: _capturedImagePaths,
        videoPath: _recordedVideoPath,
        livenessType: actionType,
        onProgress: (progress) {
          setState(() {
            _uploadProgress = progress;
          });
        },
      );

      if (result['success'] == true) {
        debugPrint('活体检测记录上传成功');
        debugPrint('图片上传结果: ${result['images']}');
        debugPrint('视频上传结果: ${result['video']}');
      } else {
        setState(() {
          _detectionError = '上传失败: ${result['error'] ?? "未知错误"}';
        });
      }
    } catch (e) {
      setState(() {
        _detectionError = '上传异常: $e';
      });
    } finally {
      setState(() {
        _isUploading = false;
      });
    }
  }

  /// 检查是否可以提交注册
  bool _canSubmit() {
    if (_faceDetectionEnabled && !_isFaceVerified) {
      return false;
    }
    if (_selectedGender == null) return false;
    if (_region == null) return false;
    return true;
  }

  String? _getSubmitBlockReason() {
    if (_faceDetectionEnabled && !_isFaceVerified) {
      return '请先完成人脸识别验证';
    }
    if (_region == null) return '请选择所在地区';
    return null;
  }

  Future<void> _handleRegister() async {
    // 表单验证
    if (!_formKey.currentState!.validate()) return;

    // 性别验证
    if (_selectedGender == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('请选择性别'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // 人脸识别验证（如果启用）
    final blockReason = _getSubmitBlockReason();
    if (blockReason != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(blockReason),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final authService = AuthService();
      await authService.init();

      await authService.register(
        RegisterRequest(
          username: _usernameController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
          nickname: _nicknameController.text.trim().isNotEmpty
              ? _nicknameController.text.trim()
              : null,
          gender: _selectedGender!.value,
          region: _region,
        ),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('注册成功')),
        );
        widget.onRegisterSuccess?.call();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('注册失败: ${e.toString().replaceFirst('Exception: ', '')}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 用户名
          TextFormField(
            controller: _usernameController,
            decoration: const InputDecoration(
              labelText: '用户名 *',
              prefixIcon: Icon(Icons.person_outline),
              border: OutlineInputBorder(),
              hintText: '3-32个字符',
            ),
            textInputAction: TextInputAction.next,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return '请输入用户名';
              }
              if (value.trim().length < 3 || value.trim().length > 32) {
                return '用户名长度必须在3-32之间';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),

          // 邮箱
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: '邮箱 *',
              prefixIcon: Icon(Icons.email_outlined),
              border: OutlineInputBorder(),
            ),
            textInputAction: TextInputAction.next,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return '请输入邮箱';
              }
              final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
              if (!emailRegex.hasMatch(value.trim())) {
                return '请输入有效的邮箱地址';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),

          // 昵称（可选）
          TextFormField(
            controller: _nicknameController,
            decoration: const InputDecoration(
              labelText: '昵称（可选）',
              prefixIcon: Icon(Icons.badge_outlined),
              border: OutlineInputBorder(),
            ),
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 16),

          // 密码
          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              labelText: '密码 *',
              prefixIcon: const Icon(Icons.lock_outline),
              border: const OutlineInputBorder(),
              hintText: '6-32个字符',
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword ? Icons.visibility_off : Icons.visibility,
                ),
                onPressed: () {
                  setState(() => _obscurePassword = !_obscurePassword);
                },
              ),
            ),
            textInputAction: TextInputAction.next,
            validator: (value) {
              if (value == null || value.isEmpty) {
                return '请输入密码';
              }
              if (value.length < 6 || value.length > 32) {
                return '密码长度必须在6-32之间';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),

          // 确认密码
          TextFormField(
            controller: _confirmPasswordController,
            obscureText: _obscureConfirmPassword,
            decoration: InputDecoration(
              labelText: '确认密码 *',
              prefixIcon: const Icon(Icons.lock_outline),
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureConfirmPassword ? Icons.visibility_off : Icons.visibility,
                ),
                onPressed: () {
                  setState(() => _obscureConfirmPassword = !_obscureConfirmPassword);
                },
              ),
            ),
            textInputAction: TextInputAction.done,
            validator: (value) {
              if (value != _passwordController.text) {
                return '两次输入的密码不一致';
              }
              return null;
            },
          ),
          const SizedBox(height: 24),

          // ==================== 人脸识别区域 ====================
          _buildFaceDetectionSection(),

          const SizedBox(height: 24),

          // 性别选择（必填）
          Text(
            '性别 *',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),

          // 已验证时显示提示
          if (_isFaceVerified)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: Colors.green.withAlpha(26),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.green.withAlpha(77)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.verified_user, color: Colors.green, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '已通过人脸识别验证，性别为: ${_selectedGender?.label ?? "未知"}',
                      style: const TextStyle(color: Colors.green),
                    ),
                  ),
                ],
              ),
            ),

          Wrap(
            spacing: 16,
            children: GenderOption.values.map((option) {
              // 当性别已被检测为男/女时，锁定选项，其他项不可选
              final bool isGenderDetected = _detectedGender != null &&
                  _detectedGender != GenderOption.other &&
                  _detectedGender != GenderOption.preferNotToSay;
              final bool isSelectable = !isGenderDetected;

              return ChoiceChip(
                label: Text(option.label),
                selected: _selectedGender == option,
                onSelected: isSelectable
                    ? (selected) {
                        setState(() {
                          _selectedGender = selected ? option : null;
                        });
                      }
                    : null,
              );
            }).toList(),
          ),

          // 人脸验证后提示
          if (_isFaceVerified && _detectedGender != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _detectedGender == GenderOption.male || _detectedGender == GenderOption.female
                    ? '人脸识别已确定性别为${_detectedGender!.label}'
                    : '人脸识别已通过',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                ),
              ),
            ),

          const SizedBox(height: 24),

          // ==================== 地区选择（必填，注册后不可更改） ====================
          Text(
            '所在地区 *',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          RegionSelectorTile(
            region: _region,
            onTap: () async {
              final result = await RegionPicker.show(context);
              if (result != null) {
                setState(() => _region = result);
              }
            },
          ),
          if (_region != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Row(
                children: [
                  Icon(Icons.lock_outline, size: 12, color: Colors.grey.shade500),
                  const SizedBox(width: 4),
                  Text(
                    '注册后不可更改，请填写常住或工作地',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 32),

          // 注册按钮
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: _isLoading || !_canSubmit() ? null : _handleRegister,
              child: _isLoading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('注册'),
            ),
          ),

          // 显示不能提交的原因
          if (!_canSubmit() && _faceDetectionEnabled && !_isFaceVerified)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _getSubmitBlockReason() ?? '',
                style: const TextStyle(color: Colors.red, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ),

          const SizedBox(height: 16),

          // 登录链接
          if (widget.onGoToLogin != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('已有账号？'),
                TextButton(
                  onPressed: widget.onGoToLogin,
                  child: const Text('立即登录'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// 构建人脸识别区域
  Widget _buildFaceDetectionSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标题和开关
          Row(
            children: [
              const Icon(Icons.face, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '人脸识别验证',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Switch(
                value: _faceDetectionEnabled,
                onChanged: _toggleFaceDetection,
              ),
            ],
          ),

          const SizedBox(height: 8),

          // 隐私提示
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.blue.withAlpha(26),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(Icons.privacy_tip, color: Colors.blue.shade700, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    FaceGenderService.privacyNotice,
                    style: TextStyle(
                      color: Colors.blue.shade700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 摄像头预览区域（按相机原生宽高比显示，不变形）
          if (_faceDetectionEnabled) ...[
            const SizedBox(height: 12),

            // 摄像头预览
            LayoutBuilder(
              builder: (context, constraints) {
                final availableWidth = constraints.maxWidth;
                final cameraValue = _cameraController?.value;
                final aspectRatio = (cameraValue != null && cameraValue.isInitialized)
                    ? cameraValue.aspectRatio
                    : (4 / 3);
                // 高度 = 宽度 / 宽高比（aspectRatio = 宽度/高度）
                final previewHeight = availableWidth / aspectRatio;

                return SizedBox(
                  width: availableWidth,
                  height: previewHeight,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      color: Colors.black,
                      child: _buildCameraPreview(),
                    ),
                  ),
                );
              },
            ),

            const SizedBox(height: 12),

            // 活体检测状态提示
            if (_isLivenessDetecting && _livenessState == LivenessState.detecting)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.orange.shade700),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '正在检测活体动作，请摇头或点头...',
                        style: TextStyle(
                          color: Colors.orange.shade800,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // 上传进度
            if (_isUploading)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            value: _uploadProgress,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.blue.shade700),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '正在上传检测记录...',
                            style: TextStyle(
                              color: Colors.blue.shade800,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: _uploadProgress,
                      backgroundColor: Colors.blue.shade100,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.blue.shade700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${(_uploadProgress * 100).toStringAsFixed(0)}%',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.blue.shade700,
                      ),
                    ),
                  ],
                ),
              ),

            // 检测按钮
            if (!_isFaceVerified && !_isLivenessDetecting)
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton.icon(
                  onPressed: _isDetecting || _isInitializingCamera
                      ? null
                      : _performFaceDetection,
                  icon: _isDetecting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.camera_alt),
                  label: Text(
                    _isDetecting
                        ? '检测中...'
                        : _isInitializingCamera
                            ? '初始化摄像头...'
                            : '开始人脸识别（含活体检测）',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),

            // 验证成功状态
            if (_isFaceVerified)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle, color: Colors.green.shade700),
                        const SizedBox(width: 8),
                        Text(
                          '验证完成，可继续注册',
                          style: TextStyle(
                            color: Colors.green.shade700,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    if (_detectedAction != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        '活体动作：${_detectedAction!.label}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.green.shade600,
                        ),
                      ),
                    ],
                    if (_capturedImagePaths.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        '已记录 ${_capturedImagePaths.length} 张图片',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.green.shade600,
                        ),
                      ),
                    ],
                    if (_recordedVideoPath != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        '已录制视频',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.green.shade600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

            // 错误提示
            if (_detectionError != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _detectionError!,
                  style: const TextStyle(color: Colors.red, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ],
      ),
    );
  }

  /// 构建摄像头预览
  Widget _buildCameraPreview() {
    if (_isInitializingCamera) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 16),
            Text(
              '正在初始化摄像头...',
              style: TextStyle(color: Colors.white70),
            ),
          ],
        ),
      );
    }

    if (_detectionError != null && _faceGenderService == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.videocam_off, color: Colors.grey.shade400, size: 48),
            const SizedBox(height: 8),
            Text(
              _detectionError!,
              style: TextStyle(color: Colors.grey.shade400),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    if (_faceGenderService?.cameraController == null ||
        !_faceGenderService!.cameraController!.value.isInitialized) {
      return const Center(
        child: Icon(Icons.videocam, color: Colors.white54, size: 48),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        // 摄像头预览
        CameraPreview(_faceGenderService!.cameraController!),

        // 活体检测中提示
        if (_isLivenessDetecting && _livenessState == LivenessState.detecting)
          Container(
            color: Colors.black38,
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.orange.withAlpha(230),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 40,
                      height: 40,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      '活体检测中',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _detectedAction == null
                          ? '请摇头或点头'
                          : '已检测: ${_detectedAction!.label}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

        // 人脸位置提示框
        if (!_isDetecting && !_isFaceVerified && !_isLivenessDetecting)
          Center(
            child: Container(
              width: 150,
              height: 180,
              decoration: BoxDecoration(
                border: Border.all(
                  color: Colors.blue.shade400,
                  width: 2,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.face,
                    color: Colors.blue.shade400,
                    size: 40,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '请将脸部对准框内',
                    style: TextStyle(
                      color: Colors.blue.shade300,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '点击按钮开始检测',
                    style: TextStyle(
                      color: Colors.grey.shade400,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ),

        // 已验证标记
        if (_isFaceVerified)
          Positioned(
            top: 8,
            right: 8,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.green,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.check,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),

        // 录制指示器
        if (_isLivenessDetecting)
          Positioned(
            top: 8,
            left: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.red,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Text(
                    'REC',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
