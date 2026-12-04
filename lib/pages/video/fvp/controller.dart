import 'dart:async';

import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/video.dart';
import 'package:PiliPlus/models/common/video/base_quality.dart';
import 'package:PiliPlus/models/common/video/video_type.dart';
import 'package:PiliPlus/models/video/play/url.dart';
import 'package:PiliPlus/models_new/video/video_detail/data.dart';
import 'package:PiliPlus/services/fvp_runtime.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:PiliPlus/utils/video_utils.dart';
import 'package:fvp/mdk.dart' as mdk;
import 'package:flutter/foundation.dart';

/// FVP（libmdk）播放适配层。
///
/// 只在设置里选择 FVP 时创建；media_kit 的 [PlPlayerController] 完全不参与。
/// 目前覆盖播放/暂停、进度、音量、倍速和 HDR/Vulkan 解码选项，后续再把
/// 弹幕、评论、分P 等能力接到这层上。
class FvpPlaybackController extends ChangeNotifier {
  FvpPlaybackController(this.args);

  final Map args;

  mdk.Player? player;
  Timer? _timer;
  bool _disposed = false;

  bool loading = true;
  String? error;
  VideoDetailData? intro;
  late int _quality = Pref.enableHdr ? 125 : Pref.defaultVideoQa;
  final Set<int> availableQualities = {};
  bool playing = false;
  int positionMs = 0;
  int durationMs = 0;
  double volume = 1.0;
  double speed = 1.0;

  int get textureId => player?.textureId.value ?? -1;

  double? get aspectRatio {
    final video = player?.mediaInfo.video;
    if (video == null || video.isEmpty) return null;
    var w = video.first.codec.width;
    var h = video.first.codec.height;
    if (w <= 0 || h <= 0) return null;
    final rotation = video.first.rotation;
    if (rotation == 90 || rotation == 270) {
      final tmp = w;
      w = h;
      h = tmp;
    }
    return w / h;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  String get bvid => (args['bvid'] as String?) ?? '';
  int? get aid => args['aid'] as int?;
  int? get cid => args['cid'] as int?;
  String? get title => args['title'] as String?;

  Future<void> load() async {
    error = null;
    loading = true;
    _notify();
    unawaited(_loadIntro());
    try {
      FvpRuntime.ensureRegistered();
      final int? cid = this.cid;
      if (cid == null) {
        throw StateError('缺少 cid');
      }
      var res = await _fetchVideo(_quality);
      // HDR 档位可能被账号/设备拒绝；失败时退回默认清晰度再试一次。
      if (res.dataOrNull == null && const {125, 126, 129}.contains(_quality)) {
        res = await _fetchVideo(Pref.defaultVideoQa);
      }
      if (_disposed) return;
      final data = res.dataOrNull;
      if (data == null) {
        final message = res is Error ? res.errMsg : null;
        throw StateError(message ?? '取流失败');
      }
      final dash = data.dash;
      final videos = dash?.video;
      if (videos == null || videos.isEmpty) {
        throw StateError('没有可播放的视频流');
      }
      // 有 HDR / 杜比视界版本时优先选它，否则按清晰度降序。
      availableQualities
        ..clear()
        ..addAll(videos.map((e) => e.id));
      final sorted = [...videos]..sort((a, b) => b.id.compareTo(a.id));
      // 优先播用户选中的档位；选不到时再挑 HDR 或最高档。
      final exact = sorted.where((e) => e.id == _quality).toList();
      final video = exact.isNotEmpty
          ? exact.first
          : sorted.firstWhere(
              (e) => e.quality.isHdr,
              orElse: () => sorted.first,
            );
      // 请求的档位可能不被账号/设备支持，回落到实际选中的流。
      if (!availableQualities.contains(_quality)) {
        _quality = video.id;
      }
      final audios = dash?.audio;
      final audio = (audios == null || audios.isEmpty) ? null : audios.first;
      final videoUrl = VideoUtils.getCdnUrl(video.playUrls);
      final audioUrl = audio == null
          ? null
          : VideoUtils.getCdnUrl(audio.playUrls, isAudio: true);

      player?.dispose();
      FvpRuntime.applyGlobal();
      final p = mdk.Player();
      player = p;
      FvpRuntime.applyTo(p);
      // B 站 CDN 需要 Referer；登录/HDR 片源还需要 Cookie。
      var cookieHeader = '';
      try {
        final cookies = await Accounts.main.cookieJar.loadForRequest(
          Uri.parse('https://www.bilibili.com'),
        );
        if (cookies.isNotEmpty) {
          cookieHeader =
              'Cookie: ${cookies.map((e) => '${e.name}=${e.value}').join('; ')}\r\n';
        }
      } catch (_) {}
      p.setProperty(
        'avformat.headers',
        'Referer: https://www.bilibili.com/\r\n'
            'User-Agent: Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36\r\n'
            '$cookieHeader',
      );
      p.media = videoUrl;
      if (audioUrl != null) {
        p.setMedia(audioUrl, mdk.MediaType.audio);
      }
      if (_disposed) {
        p.dispose();
        return;
      }
      final ret = await p.prepare().timeout(
        const Duration(seconds: 20),
        onTimeout: () => -1,
      );
      if (ret < 0) {
        throw StateError('FVP 打开失败（$ret）');
      }
      final textureId = await p
          .updateTexture(tunnel: Pref.fvpTunnel)
          .timeout(const Duration(seconds: 10), onTimeout: () => -1);
      if (textureId < 0) {
        throw StateError('视频纹理创建失败');
      }
      if (_disposed) {
        p.dispose();
        return;
      }
      p.state = mdk.PlaybackState.playing;
      durationMs = p.mediaInfo.duration;
      playing = true;
      loading = false;
      _notify();
      _startTimer();
    } catch (e, s) {
      player?.dispose();
      player = null;
      loading = false;
      error = '$e';
      if (kDebugMode) debugPrint('FVP load failed: $s');
      _notify();
    }
  }

  Future<void> _loadIntro() async {
    if (bvid.isEmpty) return;
    try {
      final res = await VideoHttp.videoIntro(bvid: bvid);
      if (_disposed) return;
      intro = res.dataOrNull;
      if (intro != null) _notify();
    } catch (_) {}
  }

  Future<LoadingState<PlayUrlModel>> _fetchVideo(int qn) {
    final int? cid = this.cid;
    if (cid == null) {
      return Future<LoadingState<PlayUrlModel>>.value(const Error('缺少 cid'));
    }
    return VideoHttp.videoUrl(
      avid: aid,
      bvid: bvid.isEmpty ? null : bvid,
      cid: cid,
      qn: qn,
      tryLook: true,
      videoType: (args['videoType'] as VideoType?) ?? VideoType.ugc,
      epid: args['epId'],
      seasonId: args['seasonId'],
    );
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      final p = player;
      if (p == null) return;
      positionMs = p.position;
      if (p.mediaInfo.duration > 0) {
        durationMs = p.mediaInfo.duration;
      }
      final state = p.state;
      final nextPlaying = state == mdk.PlaybackState.playing;
      if (nextPlaying != playing) {
        playing = nextPlaying;
      }
      _notify();
    });
  }

  int get quality => _quality;

  String qualityLabel(int qn) => VideoQuality.fromCode(qn).shortDesc;

  Future<void> setQuality(int qn) async {
    if (qn == _quality) return;
    _quality = qn;
    await load();
  }

  void togglePlay() {
    final p = player;
    if (p == null) return;
    if (p.state == mdk.PlaybackState.playing) {
      p.state = mdk.PlaybackState.paused;
      playing = false;
    } else {
      p.state = mdk.PlaybackState.playing;
      playing = true;
    }
    _notify();
  }

  Future<void> seekTo(int ms) async {
    final p = player;
    if (p == null || ms < 0) return;
    positionMs = ms;
    _notify();
    await p.seek(position: ms);
  }

  void setVolume(double value) {
    final p = player;
    if (p == null) return;
    volume = value.clamp(0, 1);
    p.volume = volume;
    _notify();
  }

  void setSpeed(double value) {
    final p = player;
    if (p == null) return;
    speed = value;
    p.playbackRate = value;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    player?.dispose();
    player = null;
    super.dispose();
  }
}
