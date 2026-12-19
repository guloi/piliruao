import 'package:PiliPlus/models_new/video/video_stein_edgeinfo/choice.dart';

class Question {
  List<Choice>? choices;
  int? id;
  int? type;
  int? startTimeR;
  int? duration;
  int? pauseVideo;
  String? title;
  int? fadeInTime;
  int? fadeOutTime;

  Question({
    this.choices,
    this.id,
    this.type,
    this.startTimeR,
    this.duration,
    this.pauseVideo,
    this.title,
    this.fadeInTime,
    this.fadeOutTime,
  });

  factory Question.fromJson(Map<String, dynamic> json) => Question(
    choices: (json['choices'] as List<dynamic>?)
        ?.map((e) => Choice.fromJson(e as Map<String, dynamic>))
        .toList(),
    id: json['id'] as int?,
    type: json['type'] as int?,
    startTimeR: json['start_time_r'] as int?,
    duration: json['duration'] as int?,
    pauseVideo: json['pause_video'] as int?,
    title: json['title'] as String?,
    fadeInTime: json['fade_in_time'] as int?,
    fadeOutTime: json['fade_out_time'] as int?,
  );
}
