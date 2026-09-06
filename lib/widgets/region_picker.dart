import 'package:flutter/material.dart';
import '../models/region_model.dart';

/// 地区选择器 - 侧滑面板，三级联动（省 → 市 → 区）
class RegionPicker extends StatefulWidget {
  final RegionPath? initialRegion;
  final ValueChanged<RegionPath> onSelected;

  const RegionPicker({
    super.key,
    this.initialRegion,
    required this.onSelected,
  });

  /// 以底部侧滑面板形式弹出
  static Future<RegionPath?> show(BuildContext context, {RegionPath? initial}) {
    return showModalBottomSheet<RegionPath>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1E2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.75,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) => RegionPicker(
          initialRegion: initial,
          onSelected: (region) => Navigator.pop(context, region),
        ),
      ),
    );
  }

  @override
  State<RegionPicker> createState() => _RegionPickerState();
}

class _RegionPickerState extends State<RegionPicker> {
  // 选择的层级索引：0=都道府县, 1=市, 2=区/町/村
  int _currentLevel = 0;
  RegionNode? _selectedPrefecture;
  RegionNode? _selectedCity;
  RegionNode? _selectedDistrict;

  List<RegionNode> get _currentList {
    if (_currentLevel == 0) return japanRegions;
    if (_currentLevel == 1 && _selectedPrefecture != null) {
      return _selectedPrefecture!.children;
    }
    if (_currentLevel == 2 && _selectedCity != null) {
      return _selectedCity!.children;
    }
    return [];
  }

  String get _title {
    if (_currentLevel == 0) return '选择都道府县';
    if (_currentLevel == 1) return '选择市';
    if (_currentLevel == 2) return '选择区/町/村';
    return '';
  }

  RegionPath? get _currentPath {
    if (_selectedPrefecture == null) return null;
    return RegionPath(
      prefecture: _selectedPrefecture!.name,
      city: _selectedCity?.name ?? '',
      district: _selectedDistrict?.name ?? '',
    );
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialRegion != null) {
      final r = widget.initialRegion!;
      for (final pref in japanRegions) {
        if (pref.name == r.prefecture) {
          _selectedPrefecture = pref;
          _currentLevel = 1;
          for (final city in pref.children) {
            if (city.name == r.city) {
              _selectedCity = city;
              _currentLevel = 2;
              for (final dist in city.children) {
                if (dist.name == r.district) {
                  _selectedDistrict = dist;
                }
              }
              break;
            }
          }
          break;
        }
      }
    }
  }

  void _selectNode(RegionNode node) {
    setState(() {
      if (_currentLevel == 0) {
        _selectedPrefecture = node;
        _selectedCity = null;
        _selectedDistrict = null;
        if (node.children.isNotEmpty) {
          _currentLevel = 1;
        } else {
          _confirmSelection();
        }
      } else if (_currentLevel == 1) {
        _selectedCity = node;
        _selectedDistrict = null;
        if (node.children.isNotEmpty) {
          _currentLevel = 2;
        } else {
          _confirmSelection();
        }
      } else if (_currentLevel == 2) {
        _selectedDistrict = node;
        _confirmSelection();
      }
    });
  }

  void _confirmSelection() {
    if (_currentPath != null) {
      widget.onSelected(_currentPath!);
    }
  }

  void _goBack() {
    if (_currentLevel > 0) {
      setState(() => _currentLevel--);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // 拖拽指示条
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Container(
            width: 40, height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        // 标题栏
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Row(
            children: [
              if (_currentLevel > 0)
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white70),
                  onPressed: _goBack,
                ),
              Expanded(
                child: Text(
                  _title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (_currentPath != null)
                TextButton(
                  onPressed: _confirmSelection,
                  child: const Text('确定', style: TextStyle(color: Colors.amber)),
                ),
            ],
          ),
        ),
        // 已选路径预览
        if (_currentPath != null)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(13),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.location_on, size: 16, color: Colors.amber),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _currentPath!.displayName,
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                ),
                if (_currentLevel < 2)
                  Text(
                    _currentLevel == 0 ? '请继续选择 ↓' : '请选择区/町/村 ↓',
                    style: TextStyle(color: Colors.white24, fontSize: 12),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        // 分隔线
        Divider(color: Colors.white.withAlpha(26), height: 1),
        // 列表
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: _currentList.length,
            itemBuilder: (context, index) {
              final node = _currentList[index];
              final isSelected = _currentLevel == 0
                  ? node.name == _selectedPrefecture?.name
                  : _currentLevel == 1
                      ? node.name == _selectedCity?.name
                      : node.name == _selectedDistrict?.name;
              final hasChildren = node.children.isNotEmpty;

              return ListTile(
                dense: true,
                selected: isSelected,
                selectedTileColor: Colors.amber.withAlpha(26),
                leading: Icon(
                  _currentLevel == 0
                      ? Icons.location_city
                      : _currentLevel == 1
                          ? Icons.location_on
                          : Icons.pin_drop,
                  size: 18,
                  color: isSelected ? Colors.amber : Colors.white38,
                ),
                title: Text(
                  node.name,
                  style: TextStyle(
                    color: isSelected ? Colors.amber : Colors.white,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                trailing: hasChildren
                    ? Icon(Icons.chevron_right, color: Colors.white24, size: 18)
                    : null,
                onTap: () => _selectNode(node),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// 地区选择入口按钮组件
class RegionSelectorTile extends StatelessWidget {
  final RegionPath? region;
  final VoidCallback onTap;

  const RegionSelectorTile({
    super.key,
    this.region,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(13),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(
              region != null ? Icons.location_on : Icons.add_location_alt,
              size: 20,
              color: region != null ? Colors.amber : Colors.white38,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                region != null ? region!.displayName : '选择所在地区 *',
                style: TextStyle(
                  color: region != null ? Colors.white : Colors.white38,
                  fontSize: 14,
                ),
              ),
            ),
            Icon(Icons.chevron_right, color: Colors.white24, size: 20),
          ],
        ),
      ),
    );
  }
}
