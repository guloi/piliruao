import 'package:PiliPlus/models_new/video/video_detail/dimension.dart';
import 'package:PiliPlus/models_new/video/video_stein_edgeinfo/skin.dart';
import 'package:PiliPlus/models_new/video/video_stein_edgeinfo/question.dart';

class Edges {
  List<Question>? questions;
  Dimension? dimension;
  Skin? skin;

  Edges({this.questions, this.dimension, this.skin});

  factory Edges.fromJson(Map<String, dynamic> json) => Edges(
    questions: (json['questions'] as List<dynamic>?)
        ?.map((e) => Question.fromJson(e as Map<String, dynamic>))
        .toList(),
    dimension: json['dimension'] == null
        ? null
        : Dimension.fromJson(json['dimension'] as Map<String, dynamic>),
    skin: json['skin'] == null
        ? null
        : Skin.fromJson(json['skin'] as Map<String, dynamic>),
  );
}
