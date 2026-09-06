/// 编辑圈信息页 - 圈主/管理员编辑圈设置
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/circle_model.dart';
import '../../providers/circle_provider.dart';

class EditCircleView extends ConsumerStatefulWidget {
  final String circleId;

  const EditCircleView({super.key, required this.circleId});

  @override
  ConsumerState<EditCircleView> createState() => _EditCircleViewState();
}

class _EditCircleViewState extends ConsumerState<EditCircleView> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final _tagsController = TextEditingController();

  CircleType _selectedType = CircleType.public;
  InviteMode _selectedMode = InviteMode.open;
  int _maxMembers = 500;
  int _currentInfoTier = 1;

  bool _isLoading = false;
  Circle? _circle;

  @override
  void initState() {
    super.initState();
    _loadCircleData();
  }

  Future<void> _loadCircleData() async {
    final circle =
        await ref.read(circleProvider.notifier).loadCircleDetail(widget.circleId);
    if (circle != null && mounted) {
      setState(() {
        _circle = circle;
        _nameController.text = circle.name;
        _descController.text = circle.description ?? '';
        _selectedType = circle.type;
        _selectedMode = circle.mode;
        _maxMembers = circle.maxMembers;
        _currentInfoTier = circle.currentInfoTier;
        _tagsController.text = circle.tags.join(', ');
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_circle == null) {
      return Scaffold(
        backgroundColor: const Color(0xFF0F0F1A),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1A),
      appBar: AppBar(
        title: const Text('编辑圈信息', style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          TextButton(
            onPressed: _isLoading ? null : _saveChanges,
            child: _isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('保存',
                    style: TextStyle(color: Color(0xFF6366F1), fontSize: 16)),
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1A1A2E), Color(0xFF0F0F1A)],
          ),
        ),
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // 圈名称
              _buildSectionTitle('基本信息'),
              const SizedBox(height: 12),
              _buildTextField(
                controller: _nameController,
                label: '圈名称',
                hint: '输入圈名称',
                maxLength: 30,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return '请输入圈名称';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // 圈描述
              _buildTextField(
                controller: _descController,
                label: '圈描述',
                hint: '描述一下这个圈的主题和规则...',
                maxLines: 4,
                maxLength: 200,
              ),
              const SizedBox(height: 24),

              // 圈类型
              _buildSectionTitle('圈设置'),
              const SizedBox(height: 12),
              _buildTypeSelector(),
              const SizedBox(height: 16),

              // 邀请模式
              _buildModeSelector(),
              const SizedBox(height: 16),

              // 最大成员数
              _buildMaxMembersSelector(),
              const SizedBox(height: 16),

              // 信息保密层级
              _buildInfoTierSelector(),
              const SizedBox(height: 24),

              // 标签
              _buildSectionTitle('标签'),
              const SizedBox(height: 12),
              _buildTextField(
                controller: _tagsController,
                label: '标签（逗号分隔）',
                hint: '例如: 游戏,开黑,组队',
                maxLength: 100,
              ),
              const SizedBox(height: 8),
              const Text(
                '标签可以帮助其他用户发现你的圈',
                style: TextStyle(color: Colors.white38, fontSize: 12),
              ),
              const SizedBox(height: 32),

              // 保存按钮
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _saveChanges,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6366F1),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    disabledBackgroundColor:
                        Colors.white.withAlpha((0.1 * 255).toInt()),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Text('保存修改',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
          color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    int maxLines = 1,
    int? maxLength,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 13)),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          style: const TextStyle(color: Colors.white),
          maxLines: maxLines,
          maxLength: maxLength,
          validator: validator,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Colors.white38),
            filled: true,
            fillColor: Colors.white.withAlpha((0.08 * 255).toInt()),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            counterStyle: const TextStyle(color: Colors.white38),
          ),
        ),
      ],
    );
  }

  Widget _buildTypeSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('圈类型',
            style: TextStyle(color: Colors.white54, fontSize: 13)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: CircleType.values.map((type) {
            final isSelected = _selectedType == type;
            return GestureDetector(
              onTap: () => setState(() => _selectedType = type),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFF6366F1)
                      : Colors.white.withAlpha((0.08 * 255).toInt()),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(type.icon,
                        size: 16,
                        color: isSelected ? Colors.white : Colors.white54),
                    const SizedBox(width: 6),
                    Text(type.label,
                        style: TextStyle(
                            color: isSelected ? Colors.white : Colors.white54,
                            fontSize: 13)),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildModeSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('邀请模式',
            style: TextStyle(color: Colors.white54, fontSize: 13)),
        const SizedBox(height: 8),
        ...InviteMode.values.map((mode) {
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: _selectedMode == mode
                  ? const Color(0xFF6366F1).withAlpha((0.15 * 255).toInt())
                  : Colors.white.withAlpha((0.05 * 255).toInt()),
              borderRadius: BorderRadius.circular(12),
              border: _selectedMode == mode
                  ? Border.all(color: const Color(0xFF6366F1), width: 1)
                  : null,
            ),
            child: RadioListTile<InviteMode>(
              title: Text(mode.label,
                  style: const TextStyle(color: Colors.white, fontSize: 14)),
              subtitle: Text(
                _getModeDescription(mode),
                style: const TextStyle(color: Colors.white38, fontSize: 12),
              ),
              value: mode,
              groupValue: _selectedMode,
              onChanged: (value) => setState(() => _selectedMode = value!),
              activeColor: const Color(0xFF6366F1),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildInfoTierSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('信息保密层级',
                style: TextStyle(color: Colors.white54, fontSize: 13)),
            const SizedBox(width: 8),
            Icon(Icons.layers, color: Colors.amber.shade300, size: 14),
            const Spacer(),
            Text('Lv.$_currentInfoTier',
                style: TextStyle(color: Colors.amber.shade300, fontSize: 14, fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '层 N 可看到 1~N 层内容，新人默认 Lv.1',
          style: TextStyle(color: Colors.white.withAlpha(100), fontSize: 11),
        ),
        const SizedBox(height: 8),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: Colors.amber.shade400,
            inactiveTrackColor: Colors.white.withAlpha((0.1 * 255).toInt()),
            thumbColor: Colors.amber.shade400,
            overlayColor: Colors.amber.withAlpha((0.2 * 255).toInt()),
          ),
          child: Slider(
            value: _currentInfoTier.toDouble(),
            min: 1,
            max: 100,
            divisions: 99,
            onChanged: (value) => setState(() => _currentInfoTier = value.toInt()),
          ),
        ),
      ],
    );
  }

  String _getModeDescription(InviteMode mode) {
    switch (mode) {
      case InviteMode.open:
        return '任何人都可以直接加入';
      case InviteMode.apply:
        return '用户需要申请，经管理员审批后加入';
      case InviteMode.inviteOnly:
        return '只有被邀请的用户才能加入';
    }
  }

  Widget _buildMaxMembersSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('最大成员数',
                style: TextStyle(color: Colors.white54, fontSize: 13)),
            const Spacer(),
            Text('$_maxMembers 人',
                style: const TextStyle(color: Color(0xFF6366F1), fontSize: 13)),
          ],
        ),
        const SizedBox(height: 8),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: const Color(0xFF6366F1),
            inactiveTrackColor: Colors.white.withAlpha((0.1 * 255).toInt()),
            thumbColor: const Color(0xFF6366F1),
            overlayColor: const Color(0xFF6366F1).withAlpha((0.2 * 255).toInt()),
          ),
          child: Slider(
            value: _maxMembers.toDouble(),
            min: 10,
            max: 1000,
            divisions: 99,
            onChanged: (value) => setState(() => _maxMembers = value.toInt()),
          ),
        ),
      ],
    );
  }

  Future<void> _saveChanges() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      // 解析标签
      final tags = _tagsController.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      final request = UpdateCircleRequest(
        name: _nameController.text.trim(),
        description: _descController.text.trim().isNotEmpty
            ? _descController.text.trim()
            : null,
        circleType: _selectedType.name.toUpperCase(),
        inviteMode: _selectedMode.name == 'inviteOnly' ? 'INVITE_ONLY' : _selectedMode.name.toUpperCase(),
        maxMembers: _maxMembers,
        tags: tags,
        currentInfoTier: _currentInfoTier,
      );

      final updatedCircle = await ref
          .read(circleProvider.notifier)
          .updateCircle(widget.circleId, request);

      if (mounted) {
        if (updatedCircle != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('圈信息已更新'),
              backgroundColor: Color(0xFF6366F1),
            ),
          );
          Navigator.pop(context);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('更新失败，请重试'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('错误: $e'),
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
}
