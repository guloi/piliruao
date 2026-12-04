import 'dart:async';
import 'dart:io' show Platform;

import 'package:PiliPlus/pages/video/fvp/controller.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Texture;
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// 条件启用的 FVP 播放页。
///
/// 视觉与交互参照原有播放器：黑色底、顶部标题、底部渐变控制栏、点击显隐、
/// 双击播放/暂停；HDR/Vulkan 解码由 FVP 设置控制。
class FvpVideoPage extends StatefulWidget {
  const FvpVideoPage({super.key});

  @override
  State<FvpVideoPage> createState() => _FvpVideoPageState();
}

class _FvpVideoPageState extends State<FvpVideoPage> {
  late final FvpPlaybackController _controller;
  double _seekValue = 0;
  bool _dragging = false;
  bool _fullscreen = false;
  bool _showControls = true;
  Timer? _hideTimer;
  bool _wasPlaying = false;

  @override
  void initState() {
    super.initState();
    _controller = FvpPlaybackController(
      (Get.arguments as Map?) ?? const <String, dynamic>{},
    )..addListener(_onChanged);
    WakelockPlus.enable();
    _controller.load();
    _bumpControls();
  }

  void _onChanged() {
    if (!mounted) return;
    if (_controller.playing != _wasPlaying) {
      _wasPlaying = _controller.playing;
      _bumpControls();
    }
    setState(() {});
  }

  void _bumpControls() {
    _hideTimer?.cancel();
    if (!_showControls) {
      setState(() => _showControls = true);
    }
    if (!_controller.playing) return;
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _showControls = false);
    });
  }

  void _toggleControls() {
    if (_showControls) {
      _hideTimer?.cancel();
      setState(() => _showControls = false);
    } else {
      _bumpControls();
    }
  }

  void _togglePlay() {
    _controller.togglePlay();
    _bumpControls();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    WakelockPlus.disable();
    _controller
      ..removeListener(_onChanged)
      ..dispose();
    if (_fullscreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]);
    }
    super.dispose();
  }

  Future<void> _toggleFullscreen() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    _fullscreen = !_fullscreen;
    await SystemChrome.setEnabledSystemUIMode(
      _fullscreen ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
    await SystemChrome.setPreferredOrientations(
      _fullscreen
          ? const [
              DeviceOrientation.landscapeLeft,
              DeviceOrientation.landscapeRight,
            ]
          : const [DeviceOrientation.portraitUp],
    );
    if (mounted) setState(() {});
  }

  static String _time(int ms) {
    final total = ms < 0 ? 0 : ms ~/ 1000;
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    return h > 0 ? '${two(h)}:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  @override
  Widget build(BuildContext context) {
    final player = _controller.player;
    final max = _controller.durationMs > 0
        ? _controller.durationMs.toDouble()
        : 1.0;
    final value = _dragging
        ? _seekValue
        : _controller.positionMs.toDouble().clamp(0.0, max).toDouble();

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (player != null)
            Center(
              child: ValueListenableBuilder<int?>(
                valueListenable: player.textureId,
                builder: (context, textureId, _) {
                  if (textureId == null || textureId < 0) {
                    return const SizedBox.shrink();
                  }
                  final ratio = _controller.aspectRatio;
                  if (ratio == null) {
                    return Texture(textureId: textureId);
                  }
                  return AspectRatio(
                    aspectRatio: ratio,
                    child: Texture(textureId: textureId),
                  );
                },
              ),
            )
          else
            const ColoredBox(color: Colors.black),
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _toggleControls,
              onDoubleTap: _togglePlay,
            ),
          ),
          if (_controller.loading)
            const Center(child: CircularProgressIndicator()),
          if (_controller.error != null) _errorView(),
          if (_controller.playing == false &&
              !_controller.loading &&
              _controller.error == null)
            Center(
              child: GestureDetector(
                onTap: _togglePlay,
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.35),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.play_arrow,
                    color: Colors.white,
                    size: 42,
                  ),
                ),
              ),
            ),
          AnimatedOpacity(
            opacity: _showControls ? 1 : 0,
            duration: const Duration(milliseconds: 180),
            child: IgnorePointer(
              ignoring: !_showControls,
              child: Stack(children: [_topBar(), _bottomBar(value, max)]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorView() {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _controller.error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                _controller.loading = true;
                _controller.load();
              },
              child: const Text('重试'),
            ),
            TextButton(
              onPressed: () {
                Pref.playerCore = 'mediaKit';
                Get.offNamed('/videoV', arguments: _controller.args);
              },
              child: const Text('切回 media_kit 播放'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topBar() {
    return Align(
      alignment: Alignment.topCenter,
      child: Container(
        padding: const EdgeInsets.only(top: 8, bottom: 24),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xCC000000), Color(0x00000000)],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Row(
            children: [
              IconButton(
                onPressed: Get.back,
                icon: const Icon(Icons.arrow_back, color: Colors.white),
              ),
              Expanded(
                child: Text(
                  _controller.title ?? 'FVP 播放',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                ),
              ),
              TextButton(
                onPressed: () {
                  PageUtils.handleWebview(
                    'https://www.bilibili.com/video/${_controller.bvid}',
                  );
                },
                child: const Text(
                  '网页',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bottomBar(double value, double max) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        padding: const EdgeInsets.only(top: 30),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [Color(0xCC000000), Color(0x00000000)],
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 2,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 6,
                  ),
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 14,
                  ),
                  activeTrackColor: Colors.white,
                  inactiveTrackColor: Colors.white30,
                  thumbColor: Colors.white,
                  overlayColor: Colors.white24,
                ),
                child: Slider(
                  value: value.clamp(0.0, max).toDouble(),
                  max: max,
                  onChanged: (v) {
                    _dragging = true;
                    _seekValue = v;
                    setState(() {});
                  },
                  onChangeEnd: (v) {
                    _dragging = false;
                    _controller.seekTo(v.round());
                    _bumpControls();
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: _togglePlay,
                      icon: Icon(
                        _controller.playing ? Icons.pause : Icons.play_arrow,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      '${_time(_controller.positionMs)} / ${_time(_controller.durationMs)}',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                    const Spacer(),
                    if (_controller.availableQualities.isNotEmpty)
                      _qualityButton(),
                    _speedButton(),
                    IconButton(
                      onPressed: _toggleFullscreen,
                      icon: Icon(
                        _fullscreen ? Icons.fullscreen_exit : Icons.fullscreen,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _qualityButton() {
    return PopupMenuButton<int>(
      tooltip: '清晰度',
      initialValue: _controller.quality,
      color: Colors.black.withValues(alpha: 0.9),
      onSelected: (qn) {
        _controller.setQuality(qn);
        _bumpControls();
      },
      itemBuilder: (context) {
        final qualities = _controller.availableQualities.toList()
          ..sort((a, b) => b.compareTo(a));
        return [
          for (final qn in qualities)
            PopupMenuItem(
              value: qn,
              child: Text(
                _controller.qualityLabel(qn),
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
            ),
        ];
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Text(
          _controller.qualityLabel(_controller.quality),
          style: const TextStyle(color: Colors.white, fontSize: 13),
        ),
      ),
    );
  }

  Widget _speedButton() {
    return PopupMenuButton<double>(
      tooltip: '倍速',
      initialValue: _controller.speed,
      color: Colors.black.withValues(alpha: 0.9),
      onSelected: (v) {
        _controller.setSpeed(v);
        _bumpControls();
      },
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: 0.5,
          child: Text('0.5x', style: TextStyle(color: Colors.white)),
        ),
        PopupMenuItem(
          value: 0.75,
          child: Text('0.75x', style: TextStyle(color: Colors.white)),
        ),
        PopupMenuItem(
          value: 1.0,
          child: Text('1.0x', style: TextStyle(color: Colors.white)),
        ),
        PopupMenuItem(
          value: 1.25,
          child: Text('1.25x', style: TextStyle(color: Colors.white)),
        ),
        PopupMenuItem(
          value: 1.5,
          child: Text('1.5x', style: TextStyle(color: Colors.white)),
        ),
        PopupMenuItem(
          value: 2.0,
          child: Text('2.0x', style: TextStyle(color: Colors.white)),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Text(
          '${_controller.speed}x',
          style: const TextStyle(color: Colors.white, fontSize: 13),
        ),
      ),
    );
  }
}
