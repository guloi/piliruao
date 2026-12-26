import 'package:material_ui/material_ui.dart';

/// 全局缓动曲线选项。
enum MotionCurveType {
  standard('标准（推荐）', Curves.fastOutSlowIn, Curves.fastOutSlowIn),
  ease('柔和', Curves.ease, Curves.ease),
  easeIn('缓入', Curves.easeIn, Curves.easeIn),
  easeOut('缓出', Curves.easeOut, Curves.easeIn),
  easeInOut('缓入缓出', Curves.easeInOut, Curves.easeInOut),
  easeOutCubic('平滑缓出', Curves.easeOutCubic, Curves.easeInCubic),
  decelerate('减速', Curves.decelerate, Curves.easeInCubic),
  easeInCubic('加速', Curves.easeInCubic, Curves.easeOutCubic),
  elasticOut('弹性', Curves.elasticOut, Curves.elasticOut),
  backOut('回弹', Curves.easeOutBack, Curves.easeInBack),
  linear('线性', Curves.linear, Curves.linear),
  original('跟随原曲线（默认）', null, null);

  const MotionCurveType(this.label, this.curve, this.reverseCurve);

  final String label;
  final Curve? curve;
  final Curve? reverseCurve;

  /// 设置页预览用曲线（跟随原曲线时使用平滑缓出）
  Curve get previewCurve => curve ?? Curves.easeOutCubic;
}
