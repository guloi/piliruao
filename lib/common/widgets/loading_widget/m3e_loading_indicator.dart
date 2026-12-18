import 'package:material_ui/material_ui.dart';

class M3ELoadingIndicator extends StatelessWidget {
  const M3ELoadingIndicator({
    super.key,
    this.size = const Size.square(60),
  });

  final Size size;

  @override
  Widget build(BuildContext context) {
    return LoadingIndicator(
      polygons: _indeterminatePolygons,
      color: ColorScheme.of(context).secondaryFixedDim,
      constraints: BoxConstraints.tightFor(
        width: size.width,
        height: size.height,
      ),
    );
  }
}

final List<RoundedPolygon> _indeterminatePolygons =
    List<RoundedPolygon>.unmodifiable(<RoundedPolygon>[
      MaterialShapes.cookie9Sided,
      MaterialShapes.pentagon,
      MaterialShapes.pill,
      MaterialShapes.sunny,
      MaterialShapes.cookie4Sided,
      MaterialShapes.oval,
      MaterialShapes.softBurst,
    ]);
