import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/models/common/fvp_decoder.dart';
import 'package:PiliPlus/models/common/hdr_debug_log_level_type.dart';
import 'package:PiliPlus/pages/setting/models/model.dart';
import 'package:PiliPlus/pages/setting/widgets/select_dialog.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/plugin/pl_player/models/hdr_config.dart';
import 'package:PiliPlus/plugin/pl_player/utils/native_video_surface_channel.dart';
import 'package:PiliPlus/services/fvp_runtime.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

/// HDR / 杜比视界专项设置页。
///
/// 从「音视频设置」进入，避免这些低频选项把主列表撑得过长。
class HdrSettingsPage extends StatefulWidget {
  const HdrSettingsPage({super.key});

  @override
  State<HdrSettingsPage> createState() => _HdrSettingsPageState();
}

class _HdrSettingsPageState extends State<HdrSettingsPage> {
  @override
  Widget build(BuildContext context) {
    // 诊断开关会改变列表里其它项的副标题，所以整页按 setState 重建。
    final settings = hdrSettings(() => setState(() {}));
    return SimpleScaffold(
      appBar: AppBar(title: const Text('HDR / 杜比视界')),
      body: ListView.builder(
        padding: const EdgeInsets.only(bottom: 100),
        itemCount: settings.length,
        itemBuilder: (context, index) => settings[index].widget,
      ),
    );
  }
}

List<SettingsModel> hdrSettings(VoidCallback setState) =>
    _fvpHdrSettings(setState);

Future<void> _showFvpDecoderDialog(
  BuildContext context,
  VoidCallback setState,
) async {
  final res = await showDialog<String>(
    context: context,
    builder: (context) => SelectDialog<String>(
      title: 'FVP 解码器',
      value: Pref.fvpDecoder,
      values: FvpDecoder.values.map((e) => (e.value, e.label)).toList(),
      subtitleBuilder: (context, index, _) => Text(
        FvpDecoder.values[index].desc,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: Theme.of(context).colorScheme.outline),
      ),
    ),
  );
  if (res != null) {
    await GStorage.setting.put(SettingBoxKey.fvpDecoder, res);
    setState();
  }
}

List<SettingsModel> _fvpHdrSettings(VoidCallback setState) => [
  _section('FVP / MDK'),
  SwitchModel(
    title: 'FVP HDR 输出',
    subtitle: '启用 MDK 的 videoout.hdr；是否真正输出 HDR 取决于显示端能力与片源',
    leading: const Icon(Icons.hdr_on),
    setKey: SettingBoxKey.fvpHdrOutput,
    defaultVal: true,
    onChanged: (value) {
      try {
        FvpRuntime.applyGlobal();
      } catch (_) {}
      setState();
    },
  ),
  NormalModel(
    title: 'FVP 解码器',
    leading: const Icon(Icons.bolt),
    getSubtitle: () {
      final decoder = FvpDecoder.fromValue(Pref.fvpDecoder);
      return '当前：${decoder.label}。${decoder.desc}（重开视频生效）';
    },
    onTap: _showFvpDecoderDialog,
  ),
  SwitchModel(
    title: 'FVP Surface 直通（tunnel）',
    subtitle:
        '解码器直接输出到 Surface，减少 GPU 拷贝；4K/HDR 更接近直通，'
        '快照和部分滤镜不可用。重开视频生效',
    leading: const Icon(Icons.fullscreen),
    setKey: SettingBoxKey.fvpTunnel,
    defaultVal: false,
  ),
  _hint(
    'FVP 的画面通过 OpenGL/SurfaceTexture（或 tunnel）出画；'
    'Vulkan 在这里作为解码后端使用。切回 media_kit 后，上面这些选项会隐藏。',
  ),
];

WidgetModel _section(String title) => WidgetModel(
  searchTitle: title,
  child: Builder(
    builder: (context) {
      final theme = Theme.of(context);
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
        child: Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    },
  ),
);

WidgetModel _hint(String text) => WidgetModel(
  child: Builder(
    builder: (context) {
      final theme = Theme.of(context);
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Text(
          text,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.outline,
          ),
        ),
      );
    },
  ),
);

Future<void> _showHdrBackendDialog(
  BuildContext context,
  VoidCallback setState,
) async {
  final res = await showDialog<String>(
    context: context,
    builder: (context) => SelectDialog<String>(
      title: 'HDR 渲染后端',
      value: Pref.hdrBackend,
      values: HdrBackend.values.map((e) => (e.value, e.label)).toList(),
    ),
  );
  if (res != null) {
    await GStorage.setting.put(SettingBoxKey.hdrBackend, res);
    // 用户主动切换后端时允许重新尝试 Vulkan；失败后仍会自动回退。
    PlPlayerController.resetVulkanFallback();
    setState();
  }
}

Future<void> _showHdrDebugDialog(
  BuildContext context,
  VoidCallback setState,
) async {
  final info =
      PlPlayerController.instance?.hdrDebugInfo ??
      PlPlayerController.lastHdrInfo;
  // 诊断关闭时不做原生层采样，只读实时 mpv 参数。
  final surfaceInfo = Pref.hdrDebug
      ? await NativeVideoSurfaceChannel.surfaceInfo()
      : null;
  final hint = Pref.hdrDebug
      ? ''
      : '诊断未开启：不记录、不输出任何 HDR 日志，'
            '下面只有实时读取的参数。需要排查时先打开「启用 HDR 诊断」。\n\n';
  final body = surfaceInfo == null
      ? info
      : '$info\n\n--- 原生层 ---\n$surfaceInfo';
  final detail = '$hint$body';
  await showDialog<void>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: Row(
          children: [
            const Expanded(child: Text('HDR 状态诊断')),
            // 诊断关闭时连日志等级入口一起收起；级别只在 Player.create 时
            // 通过 mpv_request_log_messages 下发，改完要重新打开视频。
            if (Pref.hdrDebug)
              PopupMenuButton<LogLevelType>(
                tooltip: 'mpv 日志等级',
                initialValue: Pref.logLevelType,
                onSelected: (value) {
                  GStorage.setting.put(SettingBoxKey.logLevelType, value.index);
                  setDialogState(() {});
                },
                itemBuilder: (context) => [
                  for (final item in LogLevelType.values)
                    PopupMenuItem<LogLevelType>(
                      value: item,
                      child: Text(item.label),
                    ),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.subject, size: 18),
                      const SizedBox(width: 4),
                      Text('日志 ${Pref.logLevelType.label}'),
                    ],
                  ),
                ),
              ),
          ],
        ),
        content: SingleChildScrollView(
          child: SelectableText(
            detail,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
        ),
        actions: [TextButton(onPressed: Get.back, child: const Text('关闭'))],
      ),
    ),
  );
}

Future<void> _showHdrOutputModeDialog(
  BuildContext context,
  VoidCallback setState,
) async {
  final res = await showDialog<String>(
    context: context,
    builder: (context) => SelectDialog<String>(
      title: 'HDR 输出模式',
      value: Pref.hdrOutputMode,
      values: HdrOutputMode.values.map((e) => (e.value, e.label)).toList(),
      subtitleBuilder: (context, index, _) => Text(
        HdrOutputMode.values[index].desc,
        style: TextTheme.of(context).labelSmall
            ?.copyWith(color: ColorScheme.of(context).outline),
      ),
    ),
  );
  if (res != null) {
    await GStorage.setting.put(SettingBoxKey.hdrOutputMode, res);
    PlPlayerController.instance?.applyHdrOptions();
    setState();
  }
}

Future<void> _showHdrToneMappingDialog(
  BuildContext context,
  VoidCallback setState,
) async {
  final res = await showDialog<String>(
    context: context,
    builder: (context) => SelectDialog<String>(
      title: 'HDR 色调映射',
      value: Pref.hdrToneMapping,
      values: HdrToneMapping.values.map((e) => (e.value, e.label)).toList(),
    ),
  );
  if (res != null) {
    await GStorage.setting.put(SettingBoxKey.hdrToneMapping, res);
    PlPlayerController.instance?.applyHdrOptions();
    setState();
  }
}

Future<void> _showHdrTargetPeakDialog(
  BuildContext context,
  VoidCallback setState,
) async {
  final res = await showDialog<int>(
    context: context,
    builder: (context) => SelectDialog<int>(
      title: 'HDR 目标峰值亮度',
      value: Pref.hdrTargetPeak,
      values: HdrConfig.targetPeakChoices
          .map((e) => (e, HdrConfig.targetPeakLabel(e)))
          .toList(),
    ),
  );
  if (res != null) {
    await GStorage.setting.put(SettingBoxKey.hdrTargetPeak, res);
    PlPlayerController.instance?.applyHdrOptions();
    setState();
  }
}

Future<void> _showHdrHwdecDialog(
  BuildContext context,
  VoidCallback setState,
) async {
  final res = await showDialog<String>(
    context: context,
    builder: (context) => SelectDialog<String>(
      title: 'HDR 解码方式',
      value: Pref.hdrHwdecMode,
      values: HdrHwdecMode.values.map((e) => (e.value, e.label)).toList(),
      subtitleBuilder: (context, index, _) => Text(
        HdrHwdecMode.values[index].desc,
        style: TextTheme.of(context).labelSmall
            ?.copyWith(color: ColorScheme.of(context).outline),
      ),
    ),
  );
  if (res != null) {
    await GStorage.setting.put(SettingBoxKey.hdrHwdecMode, res);
    setState();
  }
}

Future<void> _showDoviAudioOffsetDialog(
  BuildContext context,
  VoidCallback setState,
) async {
  var value = Pref.doviAudioOffset.clamp(-500, 500).toDouble();
  final result = await showDialog<int>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('Media3 音画偏移'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${value.round()} ms'),
            Slider(
              value: value,
              min: -500,
              max: 500,
              divisions: 100,
              label: '${value.round()} ms',
              onChanged: (v) => setDialogState(() => value = v),
            ),
            Text(
              '正值让视频目标位置更靠后；调大/调小直到口型与声音对齐。仅影响 profile 5 Media3 路径。',
              style: TextTheme.of(context).labelSmall
                  ?.copyWith(color: ColorScheme.of(context).outline),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: Get.back, child: const Text('取消')),
          TextButton(
            onPressed: () => Get.back(result: value.round()),
            child: const Text('保存'),
          ),
        ],
      ),
    ),
  );
  if (result != null) {
    await GStorage.setting.put(SettingBoxKey.doviAudioOffset, result);
    setState();
  }
}
