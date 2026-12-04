import 'dart:io' show Platform;

import 'package:PiliPlus/pages/video/fvp/controller.dart';
import 'package:PiliPlus/utils/page_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Texture;
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// 条件启用的 FVP 播放页：设置里把播放内核切成 FVP 后，视频跳转会走这里。
///
/// 这是第一版播放页，保留基础播放能力；弹幕、评论、分P 等仍由后续阶段接入。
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

  @override
  void initState() {
    super.initState();
    _controller = FvpPlaybackController(
      (Get.arguments as Map?) ?? const <String, dynamic>{},
    )..addListener(_onChanged);
    WakelockPlus.enable();
    _controller.load();
  }

  void _onChanged() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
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
    final duration = _controller.durationMs;
    final position = _controller.positionMs;
    final max = duration > 0 ? duration.toDouble() : 1.0;
    final value = _dragging
        ? _seekValue
        : position.toDouble().clamp(0.0, max).toDouble();

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            _topBar(),
            Expanded(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  if (_controller.loading) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (_controller.error != null) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _controller.error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white70),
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
                                Get.offNamed(
                                  '/videoV',
                                  arguments: _controller.args,
                                );
                              },
                              child: const Text('切回 media_kit 播放'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  if (player == null) {
                    return const SizedBox.shrink();
                  }
                  return GestureDetector(
                    onTap: _controller.togglePlay,
                    child: Center(
                      child: ValueListenableBuilder<int?>(
                        valueListenable: player.textureId,
                        builder: (context, textureId, _) {
                          if (textureId == null || textureId < 0) {
                            return const CircularProgressIndicator();
                          }
                          return AspectRatio(
                            aspectRatio: 16 / 9,
                            child: Texture(textureId: textureId),
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
            AnimatedBuilder(
              animation: _controller,
              builder: (context, _) => _controls(value, max),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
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
            child: const Text('网页'),
          ),
        ],
      ),
    );
  }

  Widget _controls(double value, double max) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Slider(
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
            },
          ),
          Row(
            children: [
              IconButton(
                onPressed: _controller.togglePlay,
                icon: Icon(
                  _controller.playing ? Icons.pause : Icons.play_arrow,
                  color: Colors.white,
                ),
              ),
              Text(
                '${_time(_controller.positionMs)} / ${_time(_controller.durationMs)}',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const Spacer(),
              if (_controller.availableQualities.isNotEmpty)
                PopupMenuButton<int>(
                  tooltip: '清晰度',
                  initialValue: _controller.quality,
                  onSelected: (qn) {
                    _controller.setQuality(qn);
                  },
                  itemBuilder: (context) {
                    final qualities = _controller.availableQualities.toList()
                      ..sort((a, b) => b.compareTo(a));
                    return [
                      for (final qn in qualities)
                        PopupMenuItem(
                          value: qn,
                          child: Text(_controller.qualityLabel(qn)),
                        ),
                    ];
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      _controller.qualityLabel(_controller.quality),
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
                ),
              PopupMenuButton<double>(
                tooltip: '倍速',
                initialValue: _controller.speed,
                onSelected: _controller.setSpeed,
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 0.5, child: Text('0.5x')),
                  PopupMenuItem(value: 0.75, child: Text('0.75x')),
                  PopupMenuItem(value: 1.0, child: Text('1.0x')),
                  PopupMenuItem(value: 1.25, child: Text('1.25x')),
                  PopupMenuItem(value: 1.5, child: Text('1.5x')),
                  PopupMenuItem(value: 2.0, child: Text('2.0x')),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    '${_controller.speed}x',
                    style: const TextStyle(color: Colors.white70),
                  ),
                ),
              ),
              IconButton(
                onPressed: _toggleFullscreen,
                icon: Icon(
                  _fullscreen ? Icons.fullscreen_exit : Icons.fullscreen,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
