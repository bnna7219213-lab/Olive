/// 创建圈页面
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/circle_model.dart';
import '../../providers/circle_provider.dart';

class CreateCircleView extends ConsumerStatefulWidget {
  const CreateCircleView({super.key});

  @override
  ConsumerState<CreateCircleView> createState() => _CreateCircleViewState();
}

class _CreateCircleViewState extends ConsumerState<CreateCircleView> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _tagsController = TextEditingController();

  CircleType _circleType = CircleType.public;
  InviteMode _inviteMode = InviteMode.open;
  int _maxMembers = 100;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(circleProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('创建咖梩', style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.transparent,
        elevation: 0,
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
            padding: const EdgeInsets.all(24),
            children: [
              // 圈类型选择
              _buildSectionTitle('圈类型'),
              const SizedBox(height: 12),
              _buildCircleTypeSelector(),
              const SizedBox(height: 24),

              // 基本信息
              _buildSectionTitle('基本信息'),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameController,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('圈名称（必填）', Icons.label),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? '请输入圈名称' : null,
                maxLength: 30,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descriptionController,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('圈描述（选填）', Icons.description),
                maxLines: 3,
                maxLength: 200,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _tagsController,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration(
                    '标签（用逗号分隔，如：游戏,音乐）', Icons.tag),
              ),
              const SizedBox(height: 24),

              // 邀请模式
              _buildSectionTitle('邀请模式'),
              const SizedBox(height: 12),
              _buildInviteModeSelector(),
              const SizedBox(height: 24),

              // 成员上限
              _buildSectionTitle('成员上限'),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('$_maxMembers 人',
                      style: const TextStyle(color: Colors.white)),
                ],
              ),
              Slider(
                value: _maxMembers.toDouble(),
                min: 10,
                max: 1000,
                divisions: 99,
                activeColor: const Color(0xFF6366F1),
                onChanged: (v) => setState(() => _maxMembers = v.toInt()),
              ),
              Text(
                _circleType == CircleType.private ? '私密圈建议不超过 50 人' : '',
                style: const TextStyle(color: Colors.white38, fontSize: 12),
              ),
              const SizedBox(height: 32),

              // 创建按钮
              ElevatedButton(
                onPressed: state.isCreating ? null : _createCircle,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6366F1),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: const Color(0xFF6366F1)
                      .withAlpha((0.5 * 255).toInt()),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: state.isCreating
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                              AlwaysStoppedAnimation(Colors.white),
                        ),
                      )
                    : const Text('创建咖梩',
                        style:
                            TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),

              // 错误提示
              if (state.errorMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  state.errorMessage!,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) => Text(
        title,
        style: const TextStyle(
            color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
      );

  Widget _buildCircleTypeSelector() {
    return Row(
      children: CircleType.values.map((type) {
        final isSelected = _circleType == type;
        return Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _circleType = type),
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFF6366F1)
                    : Colors.white.withAlpha((0.08 * 255).toInt()),
                borderRadius: BorderRadius.circular(12),
                border: isSelected
                    ? Border.all(color: const Color(0xFF6366F1))
                    : null,
              ),
              child: Column(
                children: [
                  Icon(type.icon,
                      color: isSelected ? Colors.white : Colors.white54,
                      size: 24),
                  const SizedBox(height: 6),
                  Text(type.label,
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.white54,
                        fontSize: 12,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.normal,
                      )),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildInviteModeSelector() {
    return Column(
      children: InviteMode.values.map((mode) {
        final isSelected = _inviteMode == mode;
        return GestureDetector(
          onTap: () => setState(() => _inviteMode = mode),
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isSelected
                  ? const Color(0xFF6366F1).withAlpha((0.15 * 255).toInt())
                  : Colors.white.withAlpha((0.05 * 255).toInt()),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected
                    ? const Color(0xFF6366F1)
                    : Colors.white12,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFF6366F1)
                          : Colors.white24,
                    ),
                  ),
                  child: isSelected
                      ? const Icon(Icons.check, size: 14, color: Color(0xFF6366F1))
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(mode.label,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w500)),
                      Text(mode.description,
                          style: const TextStyle(
                              color: Colors.white38, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  InputDecoration _inputDecoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.white38),
      prefixIcon: Icon(icon, color: Colors.white54),
      filled: true,
      fillColor: Colors.white.withAlpha((0.08 * 255).toInt()),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF6366F1)),
      ),
      counterStyle: const TextStyle(color: Colors.white38),
    );
  }

  Future<void> _createCircle() async {
    if (!_formKey.currentState!.validate()) return;

    final tags = _tagsController.text
        .split(RegExp(r'[,，]'))
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();

    // 根据圈类型自动调整邀请模式
    String inviteMode = _inviteMode.name == 'open' ? 'OPEN' : _inviteMode.name == 'apply' ? 'APPLY' : 'INVITE_ONLY';
    if (_circleType == CircleType.private && _inviteMode == InviteMode.open) {
      inviteMode = 'INVITE_ONLY';
    }

    final request = CreateCircleRequest(
      name: _nameController.text.trim(),
      description: _descriptionController.text.trim().isNotEmpty
          ? _descriptionController.text.trim()
          : null,
      circleType: _circleType.name.toUpperCase(),
      inviteMode: inviteMode,
      maxMembers: _maxMembers,
      tags: tags,
    );

    final circle =
        await ref.read(circleProvider.notifier).createCircle(request);
    if (mounted && circle != null) {
      Navigator.pop(context, circle);
    }
  }
}
