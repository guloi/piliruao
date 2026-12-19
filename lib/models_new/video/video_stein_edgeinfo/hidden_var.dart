class HiddenVar {
  num? value;
  String? id;
  String? idV2;
  int? type;
  int? isShow;
  String? name;
  int? skipOverwrite;

  HiddenVar({
    this.value,
    this.id,
    this.idV2,
    this.type,
    this.isShow,
    this.name,
    this.skipOverwrite,
  });

  factory HiddenVar.fromJson(Map<String, dynamic> json) => HiddenVar(
    value: json['value'] as num?,
    id: json['id'] as String?,
    idV2: json['id_v2'] as String?,
    type: json['type'] as int?,
    isShow: json['is_show'] as int?,
    name: json['name'] as String?,
    skipOverwrite: json['skip_overwrite'] as int?,
  );
}
