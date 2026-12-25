import 'package:PiliPlus/utils/motion.dart';
import 'package:flutter/widgets.dart'
    show ScrollController, Curves, ScrollPosition;

extension ScrollControllerExt on ScrollController {
  Future<void> animToTop() => animTo(0);

  Future<void> animTo(
    double offset, {
    Duration duration = const Duration(milliseconds: 500),
  }) {
    if (!hasClients) return Future<void>.value();
    if ((offset - this.offset).abs() >= position.viewportDimension * 7) {
      jumpTo(offset);
      return Future<void>.value();
    } else {
      return animateTo(
        offset,
        duration: duration,
        curve: const MotionCurve(Curves.easeInOut),
      );
    }
  }

  void jumpToTop() {
    jumpTo(0);
  }
}

extension ScrollPositionExt on ScrollPosition {
  void animToTop() => animTo(0);

  void animTo(
    double offset, {
    Duration duration = const Duration(milliseconds: 500),
  }) {
    if ((offset - pixels).abs() >= viewportDimension * 7) {
      jumpTo(offset);
    } else {
      animateTo(
        offset,
        duration: duration,
        curve: const MotionCurve(Curves.easeInOut),
      );
    }
  }

  void jumpToTop() {
    jumpTo(0);
  }
}
