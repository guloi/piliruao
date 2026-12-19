import 'package:PiliPlus/models_new/video/video_detail/episode.dart';

class Choice extends BaseEpisodeItem {
  String? option;
  String? condition;
  String? nativeAction;
  String? platformAction;
  int? x;
  int? y;
  int? textAlign;
  int? isDefault;
  int? isHidden;

  Choice({
    super.id,
    super.cid,
    this.option,
    this.condition,
    this.nativeAction,
    this.platformAction,
    this.x,
    this.y,
    this.textAlign,
    this.isDefault,
    this.isHidden,
  });

  factory Choice.fromJson(Map<String, dynamic> json) {
    final action = json['platform_action'] as String?;
    final jump = parsePlatformAction(action);
    return Choice(
      id: json['id'] as int? ?? jump?.edgeId,
      cid: json['cid'] as int? ?? jump?.cid,
      option: json['option'] as String?,
      condition: json['condition'] as String?,
      nativeAction: json['native_action'] as String?,
      platformAction: action,
      x: json['x'] as int?,
      y: json['y'] as int?,
      textAlign: json['text_align'] as int?,
      isDefault: json['is_default'] as int?,
      isHidden: json['is_hidden'] as int?,
    );
  }

  static (int edgeId, int cid)? parsePlatformAction(String? action) {
    final match = RegExp(
      r'JUMP\s+(\d+)\s+(\d+)',
      caseSensitive: false,
    ).firstMatch(action ?? '');
    if (match == null) return null;
    return (int.parse(match.group(1)!), int.parse(match.group(2)!));
  }
}
