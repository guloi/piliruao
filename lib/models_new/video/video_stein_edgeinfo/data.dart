import 'package:PiliPlus/models_new/video/video_stein_edgeinfo/hidden_var.dart';
import 'package:PiliPlus/models_new/video/video_stein_edgeinfo/story_node.dart';
import 'package:PiliPlus/models_new/video/video_stein_edgeinfo/edges.dart';

class EdgeInfoData {
  Edges? edges;
  String? title;
  int? edgeId;
  List<StoryNode>? storyList;
  List<HiddenVar>? hiddenVars;
  int? isLeaf;
  int? noBacktracking;
  int? noTutorial;
  int? noEvaluation;

  EdgeInfoData({
    this.edges,
    this.title,
    this.edgeId,
    this.storyList,
    this.hiddenVars,
    this.isLeaf,
    this.noBacktracking,
    this.noTutorial,
    this.noEvaluation,
  });

  factory EdgeInfoData.fromJson(Map<String, dynamic> json) => EdgeInfoData(
    edges: json['edges'] == null
        ? null
        : Edges.fromJson(json['edges'] as Map<String, dynamic>),
    title: json['title'] as String?,
    edgeId: json['edge_id'] as int?,
    storyList: (json['story_list'] as List<dynamic>?)
        ?.map((e) => StoryNode.fromJson(e as Map<String, dynamic>))
        .toList(),
    hiddenVars: (json['hidden_vars'] as List<dynamic>?)
        ?.map((e) => HiddenVar.fromJson(e as Map<String, dynamic>))
        .toList(),
    isLeaf: json['is_leaf'] as int?,
    noBacktracking: json['no_backtracking'] as int?,
    noTutorial: json['no_tutorial'] as int?,
    noEvaluation: json['no_evaluation'] as int?,
  );
}
