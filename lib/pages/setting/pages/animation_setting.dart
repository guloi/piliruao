import 'package:PiliPlus/common/widgets/motion/app_dialogs.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/models/common/motion_curve_type.dart';
import 'package:PiliPlus/pages/setting/widgets/select_dialog.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:material_ui/material_ui.dart';
import 'package:PiliPlus/utils/motion.dart';

class AnimationSettingPage extends StatefulWidget {
  const AnimationSettingPage({super.key});

  @override
  State<AnimationSettingPage> createState() => _AnimationSettingPageState();
}

class _AnimationSettingPageState extends State<AnimationSettingPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _previewController;
  late double _scale;

  @override
  void initState() {
    super.initState();
    _scale = Pref.motionDurationScale;
    _previewController = AnimationController(
      vsync: this,
      duration: AppMotion.duration(const Duration(seconds: 2)),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _previewController.dispose();
    super.dispose();
  }

  Future<void> _setBool(String key, bool value) async {
    await GStorage.setting.put(key, value);
    AppMotion.reload();
    AppMotion.applySmartDialogConfig();
    if (mounted) setState(() {});
  }

  Future<void> _selectCurve() async {
    final result = await showAppDialog<MotionCurveType>(
      context: context,
      builder: (context) => SelectDialog<MotionCurveType>(
        title: '缓动函数',
        value: Pref.motionCurveType,
        values: [
          (MotionCurveType.original, MotionCurveType.original.label),
          for (final item in MotionCurveType.values)
            if (item != MotionCurveType.original) (item, item.label),
        ],
      ),
    );
    if (result == null) return;
    await GStorage.setting.put(SettingBoxKey.motionCurveType, result.index);
    AppMotion.reload();
    AppMotion.applySmartDialogConfig();
    if (mounted) setState(() {});
  }

  Future<void> _reset() async {
    await GStorage.setting.deleteAll({
      SettingBoxKey.motionEnabled,
      SettingBoxKey.motionCurveType,
      SettingBoxKey.motionDurationScale,
      SettingBoxKey.motionPageTransition,
      SettingBoxKey.motionOverlay,
      SettingBoxKey.motionWidget,
    });
    AppMotion.reload();
    AppMotion.applySmartDialogConfig();
    if (!mounted) return;
    setState(() => _scale = Pref.motionDurationScale);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final enabled = Pref.enableMotionEffects;
    return SimpleScaffold(
      appBar: AppBar(title: const Text('动画效果')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Container(
              height: 76,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(18),
              ),
              child: AnimatedBuilder(
                animation: _previewController,
                builder: (context, _) {
                  final value = Pref.motionCurveType.previewCurve.transform(
                    _previewController.value,
                  );
                  return Align(
                    alignment: Alignment(-1 + 2 * value, 0),
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: colorScheme.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Text(
              '预览：${Pref.motionCurveType.label} · 时长倍率 ${_scale.toStringAsFixed(2)}×',
              style: TextStyle(
                fontSize: 12,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          SwitchListTile(
            title: const Text('启用全局缓动动画'),
            subtitle: const Text('可统一覆盖各动画的缓动曲线，并调整动画时长'),
            value: enabled,
            onChanged: (value) =>
                _setBool(SettingBoxKey.motionEnabled, value),
          ),
          ListTile(
            enabled: enabled,
            title: const Text('缓动函数'),
            subtitle: Text(
              Pref.motionCurveType == MotionCurveType.original
                  ? '跟随原曲线（默认）；选择其他曲线将统一覆盖所有动画'
                  : Pref.motionCurveType.label + '；已覆盖各动画原有曲线',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: enabled ? _selectCurve : null,
          ),
          ListTile(
            enabled: enabled,
            title: const Text('动画时长倍率'),
            subtitle: Text('${_scale.toStringAsFixed(2)}×（越大动画越慢）'),
          ),
          Slider(
            value: _scale,
            min: 0.5,
            max: 2.0,
            divisions: 6,
            label: '${_scale.toStringAsFixed(2)}×',
            onChanged: enabled
                ? (value) => setState(() => _scale = value)
                : null,
            onChangeEnd: enabled
                ? (value) async {
                    await GStorage.setting.put(
                      SettingBoxKey.motionDurationScale,
                      value,
                    );
                    AppMotion.reload();
                    AppMotion.applySmartDialogConfig();
                    if (mounted) setState(() => _scale = value);
                  }
                : null,
          ),
          const Divider(height: 24),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Text(
              '作用范围',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: colorScheme.primary,
              ),
            ),
          ),
          SwitchListTile(
            title: const Text('页面转场'),
            subtitle: const Text('页面进入/返回时的过渡动画'),
            value: Pref.motionPageTransition,
            onChanged: enabled
                ? (value) =>
                    _setBool(SettingBoxKey.motionPageTransition, value)
                : null,
          ),
          SwitchListTile(
            title: const Text('弹窗、底栏与菜单'),
            subtitle: const Text('对话框、底部弹层和弹出菜单的显示/隐藏动画'),
            value: Pref.motionOverlay,
            onChanged: enabled
                ? (value) => _setBool(SettingBoxKey.motionOverlay, value)
                : null,
          ),
          SwitchListTile(
            title: const Text('页内动画'),
            subtitle: const Text('控件状态变化、展开收起、滑动过渡等动画'),
            value: Pref.motionWidget,
            onChanged: enabled
                ? (value) => _setBool(SettingBoxKey.motionWidget, value)
                : null,
          ),
          const Divider(height: 24),
          ListTile(
            title: const Text('恢复默认'),
            subtitle: const Text('标准缓动 · 时长 1.00× · 全部范围开启'),
            leading: const Icon(Icons.restart_alt),
            onTap: _reset,
          ),
        ],
      ),
    );
  }
}
