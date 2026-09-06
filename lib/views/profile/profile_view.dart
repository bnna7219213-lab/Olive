/// 个人中心页面
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../providers/user_provider.dart';
import '../../core/api_config.dart';

/// 个人中心页面
class ProfileView extends ConsumerStatefulWidget {
  const ProfileView({super.key});

  @override
  ConsumerState<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends ConsumerState<ProfileView> {
  @override
  void initState() {
    super.initState();
    // 加载用户资料
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(userProvider.notifier).loadProfile();
    });
  }

  @override
  Widget build(BuildContext context) {
    final userState = ref.watch(userProvider);
    return Scaffold(
      backgroundColor: const Color(0xFF1A1A2E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF16213E),
        title: const Text(
          '个人中心',
          style: TextStyle(color: Colors.white),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit, color: Colors.white),
            onPressed: () => _openEditProfile(),
            tooltip: '编辑资料',
          ),
          IconButton(
            icon: const Icon(Icons.settings, color: Colors.white70),
            onPressed: () => _openSettings(),
            tooltip: '设置',
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (userState.isLoading) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.amber),
            );
          }

          final profile = userState.profile;
          if (profile == null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 64),
                  const SizedBox(height: 16),
                  Text(
                    userState.errorMessage ?? '加载失败',
                    style: const TextStyle(color: Colors.red),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => ref.read(userProvider.notifier).loadProfile(),
                    child: const Text('重试'),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () => ref.read(userProvider.notifier).refreshProfile(),
            color: Colors.amber,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                children: [
                  // 用户信息卡片
                  _buildUserInfoCard(profile),
                  // 数据统计
                  _buildStatsCard(profile),
                  // 功能菜单
                  _buildMenuSection(),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// 用户信息卡片
  Widget _buildUserInfoCard(profile) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF16213E), Color(0xFF0F3460)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // 头像
          GestureDetector(
            onTap: _showAvatarOptions,
            child: Stack(
              children: [
                CircleAvatar(
                  radius: 50,
                  backgroundColor: Colors.amber,
                  backgroundImage: profile.avatar != null
                      ? NetworkImage('${ApiConfig.baseUrl}${profile.avatar}')
                      : null,
                  child: profile.avatar == null
                      ? Text(
                          profile.nickname.isNotEmpty
                              ? profile.nickname[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                            fontSize: 36,
                            color: Color(0xFF1A1A2E),
                            fontWeight: FontWeight.bold,
                          ),
                        )
                      : null,
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: const BoxDecoration(
                      color: Colors.amber,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.camera_alt,
                      size: 16,
                      color: Color(0xFF1A1A2E),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // 昵称
          Text(
            profile.nickname,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          // 用户名
          Text(
            '@${profile.username}',
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 14,
            ),
          ),
          // 金币
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.monetization_on, color: Colors.amber, size: 20),
                const SizedBox(width: 8),
                Text(
                  '${profile.coinBalance}',
                  style: const TextStyle(
                    color: Colors.amber,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          // 个人简介
          if (profile.bio != null && profile.bio!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              profile.bio!,
              style: const TextStyle(color: Colors.white70, fontSize: 14),
              textAlign: TextAlign.center,
            ),
          ],
          // 更多信息
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (profile.gender != null)
                _InfoChip(
                  icon: profile.gender == 'male'
                      ? Icons.male
                      : profile.gender == 'female'
                          ? Icons.female
                          : Icons.person,
                  label: profile.genderLabel,
                ),
              if (profile.location != null && profile.location!.isNotEmpty) ...[
                const SizedBox(width: 12),
                _InfoChip(
                  icon: Icons.location_on,
                  label: profile.location!,
                ),
              ],
              if (profile.birthday != null && profile.birthday!.isNotEmpty) ...[
                const SizedBox(width: 12),
                _InfoChip(
                  icon: Icons.cake,
                  label: profile.birthday!,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  /// 数据统计卡片
  Widget _buildStatsCard(profile) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF16213E),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _StatItem(
            value: profile.followingCount.toString(),
            label: '关注',
            icon: Icons.person_add,
          ),
          Container(
            width: 1,
            height: 40,
            color: Colors.white24,
          ),
          _StatItem(
            value: profile.followerCount.toString(),
            label: '粉丝',
            icon: Icons.people,
          ),
          Container(
            width: 1,
            height: 40,
            color: Colors.white24,
          ),
          _StatItem(
            value: profile.postCount.toString(),
            label: '发帖',
            icon: Icons.article,
          ),
        ],
      ),
    );
  }

  /// 功能菜单
  Widget _buildMenuSection() {
    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF16213E),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          _MenuItem(
            icon: Icons.article,
            title: '我的帖子',
            onTap: () {},
          ),
          const Divider(color: Colors.white12, height: 1),
          _MenuItem(
            icon: Icons.favorite,
            title: '我的收藏',
            onTap: () {},
          ),
          const Divider(color: Colors.white12, height: 1),
          _MenuItem(
            icon: Icons.history,
            title: '金币记录',
            onTap: () => _showCoinHistory(),
          ),
          const Divider(color: Colors.white12, height: 1),
          _MenuItem(
            icon: Icons.card_membership,
            title: '我的成就',
            onTap: () {},
          ),
          const Divider(color: Colors.white12, height: 1),
          _MenuItem(
            icon: Icons.security,
            title: '修改密码',
            onTap: () => _showChangePassword(),
          ),
          const Divider(color: Colors.white12, height: 1),
          _MenuItem(
            icon: Icons.help,
            title: '帮助与反馈',
            onTap: () {},
          ),
          const Divider(color: Colors.white12, height: 1),
          _MenuItem(
            icon: Icons.info,
            title: '关于',
            onTap: () => _showAbout(),
          ),
        ],
      ),
    );
  }

  /// 头像选项
  void _showAvatarOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF16213E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera, color: Colors.amber),
                title: const Text('拍照', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library, color: Colors.amber),
                title: const Text('从相册选择', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.cancel, color: Colors.grey),
                title: const Text('取消', style: TextStyle(color: Colors.grey)),
                onTap: () => Navigator.pop(ctx),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 选择图片
  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: source, imageQuality: 80);

    if (image != null) {
      final success = await ref.read(userProvider.notifier).uploadAvatar(image.path);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(success != null ? '头像上传成功' : '头像上传失败'),
            backgroundColor: success != null ? Colors.green : Colors.red,
          ),
        );
      }
    }
  }

  /// 打开编辑资料页面
  void _openEditProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const EditProfileView()),
    );
  }

  /// 打开设置页面
  void _openSettings() {
    // TODO: 打开设置页面
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('设置功能开发中...')),
    );
  }

  /// 显示金币记录
  void _showCoinHistory() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF16213E),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (ctx, scrollController) => _CoinHistorySheet(
          scrollController: scrollController,
        ),
      ),
    );
  }

  /// 显示修改密码
  void _showChangePassword() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ChangePasswordView()),
    );
  }

  /// 显示关于
  void _showAbout() {
    showAboutDialog(
      context: context,
      applicationName: 'Olive',
      applicationVersion: '1.0.0',
      applicationIcon: const Icon(Icons.radio, size: 48, color: Colors.amber),
      children: [
        const Text(
          'Olive 是一款语音社交应用，提供实时语音聊天、礼物互动等丰富功能。',
          style: TextStyle(color: Colors.white70),
        ),
      ],
    );
  }
}

/// 信息标签组件
class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white54),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// 统计项组件
class _StatItem extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;

  const _StatItem({
    required this.value,
    required this.label,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: Colors.amber, size: 24),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: const TextStyle(color: Colors.white54, fontSize: 12),
        ),
      ],
    );
  }
}

/// 菜单项组件
class _MenuItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _MenuItem({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: Colors.amber),
      title: Text(title, style: const TextStyle(color: Colors.white)),
      trailing: const Icon(Icons.chevron_right, color: Colors.white54),
      onTap: onTap,
    );
  }
}

/// 金币记录面板
class _CoinHistorySheet extends ConsumerStatefulWidget {
  final ScrollController scrollController;

  const _CoinHistorySheet({required this.scrollController});

  @override
  ConsumerState<_CoinHistorySheet> createState() => _CoinHistorySheetState();
}

class _CoinHistorySheetState extends ConsumerState<_CoinHistorySheet> {
  @override
  void initState() {
    super.initState();
    ref.read(userProvider.notifier).loadCoinHistory();
  }

  @override
  Widget build(BuildContext context) {
    final userState = ref.watch(userProvider);
    return Column(
          children: [
            // 标题栏
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Colors.white12)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.monetization_on, color: Colors.amber),
                  const SizedBox(width: 8),
                  const Text(
                    '金币记录',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '余额: ${userState.profile?.coinBalance ?? 0}',
                    style: const TextStyle(color: Colors.amber),
                  ),
                ],
              ),
            ),
            // 记录列表
            Expanded(
              child: userState.coinHistory.isEmpty
                  ? const Center(
                      child: Text(
                        '暂无金币记录',
                        style: TextStyle(color: Colors.white54),
                      ),
                    )
                  : ListView.builder(
                      controller: widget.scrollController,
                      itemCount: userState.coinHistory.length,
                      itemBuilder: (context, index) {
                        final item = userState.coinHistory[index];
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: item.isPositive
                                ? Colors.green.withValues(alpha: 0.2)
                                : Colors.red.withValues(alpha: 0.2),
                            child: Icon(
                              item.isPositive
                                  ? Icons.add_circle
                                  : Icons.remove_circle,
                              color: item.isPositive
                                  ? Colors.green
                                  : Colors.red,
                            ),
                          ),
                          title: Text(
                            item.typeLabel,
                            style: const TextStyle(color: Colors.white),
                          ),
                          subtitle: Text(
                            item.reason ?? '',
                            style: const TextStyle(color: Colors.white54),
                          ),
                          trailing: Text(
                            '${item.isPositive ? '+' : '-'}${item.amount}',
                            style: TextStyle(
                              color: item.isPositive
                                  ? Colors.green
                                  : Colors.red,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
  }
}

/// 编辑资料页面
class EditProfileView extends ConsumerStatefulWidget {
  const EditProfileView({super.key});

  @override
  ConsumerState<EditProfileView> createState() => _EditProfileViewState();
}

class _EditProfileViewState extends ConsumerState<EditProfileView> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nicknameController;
  late TextEditingController _bioController;
  late TextEditingController _locationController;
  String? _selectedGender;
  String? _selectedBirthday;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(userProvider).profile;
    _nicknameController = TextEditingController(text: profile?.nickname ?? '');
    _bioController = TextEditingController(text: profile?.bio ?? '');
    _locationController = TextEditingController(text: profile?.location ?? '');
    _selectedGender = profile?.gender;
    _selectedBirthday = profile?.birthday;
  }

  @override
  void dispose() {
    _nicknameController.dispose();
    _bioController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userState = ref.watch(userProvider);
    return Scaffold(
      backgroundColor: const Color(0xFF1A1A2E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF16213E),
        title: const Text('编辑资料', style: TextStyle(color: Colors.white)),
        actions: [
          TextButton(
            onPressed: userState.isUpdating ? null : _saveProfile,
            child: userState.isUpdating
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.amber,
                    ),
                  )
                : const Text(
                    '保存',
                    style: TextStyle(color: Colors.amber, fontSize: 16),
                  ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // 昵称
            _buildTextField(
              controller: _nicknameController,
              label: '昵称',
              hint: '请输入昵称',
              maxLength: 50,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return '请输入昵称';
                }
                if (value.length > 50) {
                  return '昵称不能超过50个字符';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // 性别
            _buildDropdownField(
              label: '性别',
              value: _selectedGender,
              items: const [
                DropdownMenuItem(value: null, child: Text('保密')),
                DropdownMenuItem(value: 'male', child: Text('男')),
                DropdownMenuItem(value: 'female', child: Text('女')),
              ],
              onChanged: (value) {
                setState(() => _selectedGender = value);
              },
            ),
            const SizedBox(height: 16),

            // 生日
            _buildDateField(
              label: '生日',
              value: _selectedBirthday,
              onChanged: (value) {
                setState(() => _selectedBirthday = value);
              },
            ),
            const SizedBox(height: 16),

            // 所在地
            _buildTextField(
              controller: _locationController,
              label: '所在地',
              hint: '请输入所在地',
              maxLength: 50,
            ),
            const SizedBox(height: 16),

            // 个人简介
            _buildTextField(
              controller: _bioController,
              label: '个人简介',
              hint: '介绍一下自己吧~',
              maxLength: 200,
              maxLines: 4,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    String? hint,
    int? maxLength,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 14),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          maxLength: maxLength,
          maxLines: maxLines,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Colors.white24),
            counterStyle: const TextStyle(color: Colors.white54),
            filled: true,
            fillColor: const Color(0xFF16213E),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.amber),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.red),
            ),
          ),
          validator: validator,
        ),
      ],
    );
  }

  Widget _buildDropdownField({
    required String label,
    required String? value,
    required List<DropdownMenuItem<String?>> items,
    required void Function(String?) onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 14),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: const Color(0xFF16213E),
            borderRadius: BorderRadius.circular(12),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String?>(
              value: value,
              isExpanded: true,
              dropdownColor: const Color(0xFF16213E),
              style: const TextStyle(color: Colors.white),
              items: items,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDateField({
    required String label,
    required String? value,
    required void Function(String) onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 14),
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: () async {
            final date = await showDatePicker(
              context: context,
              initialDate: DateTime.now(),
              firstDate: DateTime(1900),
              lastDate: DateTime.now(),
              builder: (context, child) {
                return Theme(
                  data: Theme.of(context).copyWith(
                    colorScheme: const ColorScheme.dark(
                      primary: Colors.amber,
                      surface: Color(0xFF16213E),
                    ),
                  ),
                  child: child!,
                );
              },
            );
            if (date != null) {
              onChanged(date.toIso8601String().split('T')[0]);
            }
          },
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF16213E),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Text(
                  value ?? '请选择',
                  style: TextStyle(
                    color: value != null ? Colors.white : Colors.white54,
                  ),
                ),
                const Spacer(),
                const Icon(Icons.calendar_today, color: Colors.white54),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    final success = await ref.read(userProvider.notifier).updateProfile(
          nickname: _nicknameController.text.trim(),
          bio: _bioController.text.trim(),
          gender: _selectedGender,
          birthday: _selectedBirthday,
          location: _locationController.text.trim(),
        );

    if (mounted) {
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('资料更新成功'), backgroundColor: Colors.green),
        );
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ref.read(userProvider).errorMessage ?? '更新失败'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}

/// 修改密码页面
class ChangePasswordView extends ConsumerStatefulWidget {
  const ChangePasswordView({super.key});

  @override
  ConsumerState<ChangePasswordView> createState() => _ChangePasswordViewState();
}

class _ChangePasswordViewState extends ConsumerState<ChangePasswordView> {
  final _formKey = GlobalKey<FormState>();
  final _oldPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _oldPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1A1A2E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF16213E),
        title: const Text('修改密码', style: TextStyle(color: Colors.white)),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // 旧密码
            _buildPasswordField(
              controller: _oldPasswordController,
              label: '旧密码',
              hint: '请输入旧密码',
              obscure: _obscureOld,
              onToggle: () => setState(() => _obscureOld = !_obscureOld),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return '请输入旧密码';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // 新密码
            _buildPasswordField(
              controller: _newPasswordController,
              label: '新密码',
              hint: '请输入新密码',
              obscure: _obscureNew,
              onToggle: () => setState(() => _obscureNew = !_obscureNew),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return '请输入新密码';
                }
                if (value.length < 6) {
                  return '密码不能少于6个字符';
                }
                if (value.length > 20) {
                  return '密码不能超过20个字符';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // 确认密码
            _buildPasswordField(
              controller: _confirmPasswordController,
              label: '确认密码',
              hint: '请再次输入新密码',
              obscure: _obscureConfirm,
              onToggle: () => setState(() => _obscureConfirm = !_obscureConfirm),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return '请再次输入新密码';
                }
                if (value != _newPasswordController.text) {
                  return '两次输入的密码不一致';
                }
                return null;
              },
            ),
            const SizedBox(height: 32),

            // 提交按钮
            Builder(
              builder: (context) {
                final isUpdating = ref.watch(userProvider).isUpdating;
                return ElevatedButton(
                  onPressed: isUpdating ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: isUpdating
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF1A1A2E),
                          ),
                        )
                      : const Text(
                          '确认修改',
                          style: TextStyle(
                            color: Color(0xFF1A1A2E),
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required bool obscure,
    required VoidCallback onToggle,
    required String? Function(String?) validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 14),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          obscureText: obscure,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Colors.white24),
            filled: true,
            fillColor: const Color(0xFF16213E),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.amber),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.red),
            ),
            suffixIcon: IconButton(
              icon: Icon(
                obscure ? Icons.visibility_off : Icons.visibility,
                color: Colors.white54,
              ),
              onPressed: onToggle,
            ),
          ),
          validator: validator,
        ),
      ],
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final success = await ref.read(userProvider.notifier).changePassword(
          _oldPasswordController.text,
          _newPasswordController.text,
        );

    if (mounted) {
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('密码修改成功'), backgroundColor: Colors.green),
        );
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ref.read(userProvider).errorMessage ?? '修改失败'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}
