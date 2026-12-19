class StoryNode {
  int? nodeId;
  int? edgeId;
  String? title;
  int? cid;
  int? startPos;
  String? cover;
  int? isCurrent;
  int? cursor;

  StoryNode({
    this.nodeId,
    this.edgeId,
    this.title,
    this.cid,
    this.startPos,
    this.cover,
    this.isCurrent,
    this.cursor,
  });

  factory StoryNode.fromJson(Map<String, dynamic> json) => StoryNode(
    nodeId: json['node_id'] as int?,
    edgeId: json['edge_id'] as int?,
    title: json['title'] as String?,
    cid: json['cid'] as int?,
    startPos: json['start_pos'] as int?,
    cover: json['cover'] as String?,
    isCurrent: json['is_current'] as int?,
    cursor: json['cursor'] as int?,
  );
}
