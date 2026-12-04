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

List<SettingsModel> hdrSettings(VoidCallback setState) {
  if (Pref.playerCore == 'fvp') {
    return _fvpHdrSettings(setState);
  }
  final bool hdrEnabled = Pref.enableHdr;
  return [
    _section('基础'),
    SwitchModel(
      title: 'HDR 支持',
      subtitle: '总开关。关闭后不启用 HDR / 杜比视界的色调映射与广色域处理，'
          '色彩、解码与杜比视界选项会一并隐藏',
      leading: const Icon(Icons.hdr_on),
      setKey: SettingBoxKey.enableHdr,
      defaultVal: true,
      onChanged: (value) {
        PlPlayerController.instance?.applyHdrOptions();
        setState();
      },
    ),
    NormalModel(
      title: 'HDR 输出模式',
      leading: const Icon(Icons.hdr_auto),
      getSubtitle: () {
        final mode = HdrOutputMode.fromValue(Pref.hdrOutputMode);
        return '当前：${mode.label}\n${mode.desc}';
      },
      onTap: _showHdrOutputModeDialog,
    ),
    const SwitchModel(
      title: 'HDR 直通出画',
      subtitle:
          'HDR / 杜比视界片源改用 Flutter 之下的 SurfaceView 出画：'
          'MediaCodec 直通由解码器送显，gpu-next 则通过 Vulkan 交换链协商 HDR',
      leading: Icon(Icons.hdr_strong),
      setKey: SettingBoxKey.hdrSurface,
      defaultVal: true,
    ),
    if (hdrEnabled) ...[
      _section('色彩与画质'),
      NormalModel(
        title: 'HDR 色调映射',
        leading: const Icon(Icons.gradient_outlined),
        getSubtitle: () =>
            '当前：${HdrToneMapping.fromValue(Pref.hdrToneMapping).label}'
            '（此项即 mpv 的 --tone-mapping）',
        onTap: _showHdrToneMappingDialog,
      ),
      NormalModel(
        title: 'HDR 目标峰值亮度',
        leading: const Icon(Icons.brightness_6_outlined),
        getSubtitle: () =>
            '当前：${HdrConfig.targetPeakLabel(Pref.hdrTargetPeak)}。'
            '自动时由片源与显示设备能力决定（此项即 mpv 的 --target-peak）',
        onTap: _showHdrTargetPeakDialog,
      ),
      SwitchModel(
        title: 'HDR 动态峰值检测',
        subtitle: '逐帧统计画面峰值亮度，高光细节更完整，会增加少量 GPU 开销'
            '（此项即 mpv 的 --hdr-compute-peak）',
        leading: const Icon(Icons.auto_graph),
        setKey: SettingBoxKey.hdrComputePeak,
        defaultVal: true,
        onChanged: (value) => PlPlayerController.instance?.applyHdrOptions(),
      ),
      _section('解码与渲染'),
      NormalModel(
        title: 'HDR 解码方式',
        leading: const Icon(Icons.memory_outlined),
        getSubtitle: () {
          final mode = HdrHwdecMode.fromValue(Pref.hdrHwdecMode);
          return '当前：${mode.label}。${mode.desc}';
        },
        onTap: _showHdrHwdecDialog,
      ),
      NormalModel(
        title: 'HDR 渲染后端',
        leading: const Icon(Icons.tune),
        getSubtitle: () {
          final backend = HdrBackend.fromValue(Pref.hdrBackend);
          if (Pref.defaultGpuNext) {
            final api = GpuNextApi.fromValue(Pref.gpuNextApi);
            return '当前：${backend.label}。已开启「默认 gpu-next」'
                '（渲染 API：${Pref.gpuNextSplitHdr ? 'SDR Vulkan / HDR OpenGL 分流' : api.label}）：'
                '${Pref.gpuNextSplitHdr ? 'HDR / 杜比视界固定走 gpu-next OpenGL，' : (Pref.gpuNextHdrMediaCodec ? 'HDR / 杜比视界会切回 MediaCodec 直通，' : '')}'
                '此项只在关闭「默认 gpu-next」后生效。';
          }
          return '当前：${backend.label}。${backend.desc}';
        },
        onTap: _showHdrBackendDialog,
      ),
      _section('杜比视界'),
      const SwitchModel(
        title: '杜比视界兼容模式',
        subtitle:
            '仅对 profile 5 生效：mediacodec_embed / gpu 直通会把它当成 SDR 导致偏色，'
            '开启后若存在同分辨率 HDR10 片源则改用 HDR10；'
            'gpu-next 会直接解析 DoVi RPU，选择它时本开关不再回退',
        leading: Icon(Icons.brightness_high),
        setKey: SettingBoxKey.dolbyVisionFallback,
        defaultVal: true,
      ),
      const SwitchModel(
        title: 'profile 5 Media3 解码（实验）',
        subtitle:
            '用 ExoPlayer/MediaCodec 解码 profile 5，作为 mediacodec_embed / gpu 的兜底；'
            '选择 gpu-next 时优先由 libplacebo 出画，本开关不生效。'
            '音频也由 ExoPlayer 播放，mpv 只保留时间轴，可能有音画不同步',
        leading: Icon(Icons.movie_filter_outlined),
        setKey: SettingBoxKey.media3Dovi,
        defaultVal: false,
      ),
      NormalModel(
        title: 'Media3 音画偏移',
        leading: const Icon(Icons.sync_alt),
        getSubtitle: () =>
            '当前：${Pref.doviAudioOffset} ms'
            '（仅 profile 5 Media3 路径；正值让视频目标位置更靠后）',
        onTap: _showDoviAudioOffsetDialog,
      ),
    ],
    if (!hdrEnabled)
      _hint('HDR 支持已关闭，色彩、解码与杜比视界选项已隐藏。'),
    _section('诊断'),
    SwitchModel(
      title: '启用 HDR 诊断',
      subtitle: '开启后才收集 mpv 的 VO / 交换链日志、全屏与半屏快照、原生 Surface 采样；'
          '关闭后不记录、不输出任何 HDR 日志。开关立即生效，日志等级要重开视频',
      leading: const Icon(Icons.bug_report_outlined),
      setKey: SettingBoxKey.hdrDebug,
      defaultVal: false,
      onChanged: (value) {
        PlPlayerController.instance?.refreshHdrDiagnostics();
        setState();
      },
    ),
    NormalModel(
      title: 'HDR 状态诊断',
      getSubtitle: () => Pref.hdrDebug
          ? '查看当前片源的 mpv 色彩、解码方式与色调映射参数，用于排查 HDR 不生效'
          : '诊断未开启：只显示实时参数，不记录、不输出任何 HDR 日志',
      leading: const Icon(Icons.bug_report),
      onTap: _showHdrDebugDialog,
    ),
    if (Pref.hdrDebug)
      SwitchModel(
        title: '（诊断）全屏半分辨率出画',
        subtitle:
            '全屏时仍按半屏的像素尺寸写 mpv 交换链，由系统放大到全屏。'
            '用于排查 gpu-next 全屏变暗到底是交换链尺寸还是合成路径导致：'
            '开启后若全屏亮度正常，说明与图层/交换链尺寸有关',
        leading: const Icon(Icons.fullscreen_exit),
        setKey: SettingBoxKey.hdrFullScreenHalfRes,
        defaultVal: false,
        onChanged: (value) =>
            PlPlayerController.instance?.refreshNativeSurfaceSizeDebug(),
      ),
  ];
}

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
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: Theme.of(context).colorScheme.outline,
        ),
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
    subtitle: '解码器直接输出到 Surface，减少 GPU 拷贝；4K/HDR 更接近直通，'
        '快照和部分滤镜不可用。重开视频生效',
    leading: const Icon(Icons.fullscreen),
    setKey: SettingBoxKey.fvpTunnel,
    defaultVal: false,
  ),
  _hint('FVP 的画面通过 OpenGL/SurfaceTexture（或 tunnel）出画；'
      'Vulkan 在这里作为解码后端使用。切回 media_kit 后，上面这些选项会隐藏。'),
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
                  GStorage.setting.put(
                    SettingBoxKey.logLevelType,
                    value.index,
                  );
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
        actions: [
          TextButton(onPressed: Get.back, child: const Text('关闭')),
        ],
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
        style: TextTheme.of(context).labelSmall?.copyWith(
          color: ColorScheme.of(context).outline,
        ),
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
        style: TextTheme.of(context).labelSmall?.copyWith(
          color: ColorScheme.of(context).outline,
        ),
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
              style: TextTheme.of(context).labelSmall?.copyWith(
                color: ColorScheme.of(context).outline,
              ),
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
