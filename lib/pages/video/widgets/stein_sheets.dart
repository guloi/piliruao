import 'dart:async';

import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/pages/video/controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:PiliPlus/common/widgets/motion/app_dialogs.dart';

String? _httpsCover(String? value) {
  final source = value?.trim();
  if (source == null || source.isEmpty) return null;
  if (source.startsWith('//')) return 'https:$source';
  return source.replaceFirst(RegExp(r'^http://'), 'https://');
}

Future<void> showSteinHistorySheet(
  BuildContext context,
  VideoDetailController ctr,
) {
  return showAppModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      final nodes = ctr.steinHistoryNodes;
      final currentEdge = ctr.steinEdgeInfo?.edgeId;
      final currentCid = ctr.cid.value;
      var currentIndex = -1;
      for (var i = 0; i < nodes.length; i++) {
        final node = nodes[i];
        if ((currentEdge != null && node.edgeId == currentEdge) ||
            (currentCid != 0 && node.cid == currentCid)) {
          currentIndex = i;
        }
      }
      if (currentIndex < 0 && nodes.isNotEmpty) {
        currentIndex = nodes.length - 1;
      }

      return SafeArea(
        top: false,
        child: Container(
          height: MediaQuery.sizeOf(sheetContext).height * 0.72,
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(20),
            ),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.outlineVariant,
                  borderRadius: const BorderRadius.all(Radius.circular(2)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 8, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '进度回溯',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (ctr.steinCanRestart)
                      TextButton.icon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          unawaited(ctr.onSteinRestart());
                        },
                        icon: const Icon(Icons.restart_alt_rounded, size: 18),
                        label: const Text(
                          '重新开始',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: nodes.isEmpty
                    ? Center(
                        child: Text(
                          '暂无可回溯的节点',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.outline,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        itemCount: nodes.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final node = nodes[index];
                          final isCurrent = index == currentIndex;
                          final cover = _httpsCover(node.cover);
                          final title = (node.title ?? '').trim();
                          return Material(
                            color: isCurrent
                                ? theme.colorScheme.primaryContainer.withValues(
                                    alpha: 0.45,
                                  )
                                : Colors.transparent,
                            borderRadius: const BorderRadius.all(
                              Radius.circular(14),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () {
                                Navigator.of(sheetContext).pop();
                                if (!isCurrent) {
                                  unawaited(
                                    ctr.jumpToSteinStoryNode(node),
                                  );
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 88,
                                      height: 50,
                                      child: ClipRRect(
                                        borderRadius: const BorderRadius.all(
                                          Radius.circular(8),
                                        ),
                                        child: NetworkImgLayer.adaptive(
                                          src: cover,
                                          quality: 60,
                                          type: .emote,
                                          fit: .cover,
                                          isCacheWidth: true,
                                          placeHolder: () => Container(
                                            color: theme
                                                .colorScheme
                                                .surfaceContainerHighest,
                                            child: Icon(
                                              Icons.movie_outlined,
                                              color: theme.colorScheme.outline,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Text(
                                        title.isEmpty
                                            ? '节点 ${index + 1}'
                                            : title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ),
                                    if (isCurrent)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          left: 8,
                                        ),
                                        child: Icon(
                                          Icons.location_on_rounded,
                                          color: theme.colorScheme.primary,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> showSteinInfoSheet(
  BuildContext context,
  VideoDetailController ctr,
) {
  return showAppModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      final info = ctr.steinEdgeInfo;
      final question = ctr.steinQuestion;
      final choices = ctr.steinVisibleChoices;
      final history = ctr.steinHistoryNodes;
      final variables = ctr.steinVariables;
      final hiddenVars = info?.hiddenVars ?? const [];
      final title = (ctr.steinTitle ?? '').trim();

      Widget section(String text) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Text(
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
      );

      Widget row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 88,
              child: Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      );

      return SafeArea(
        top: false,
        child: Container(
          height: MediaQuery.sizeOf(sheetContext).height * 0.68,
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(20),
            ),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.outlineVariant,
                  borderRadius: const BorderRadius.all(Radius.circular(2)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 8, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '互动视频信息',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: const Icon(Icons.close, size: 20),
                      tooltip: '关闭',
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    row('互动图版本', ctr.graphVersion?.toString() ?? '-'),
                    row(
                      '当前节点',
                      title.isEmpty
                          ? '-'
                          : '$title（edge ${info?.edgeId ?? '-'}）',
                    ),
                    row('节点类型', ctr.steinNodeTypeLabel),
                    row(
                      '历史节点',
                      '${history.length} 个'
                          '${ctr.steinNoBacktracking ? '（禁止回溯）' : ''}',
                    ),
                    if (question != null)
                      row(
                        '题目',
                        'id=${question.id ?? '-'}，type=${question.type ?? '-'}'
                            '${question.startTimeR == null ? '' : '，start_time_r=${question.startTimeR}'}',
                      ),
                    row(
                      '可见选项',
                      choices.isEmpty
                          ? '无'
                          : '${choices.length} 个'
                                '${ctr.steinQuestion?.choices == null ? '' : ' / 共 ${ctr.steinQuestion!.choices!.length} 个'}',
                    ),
                    if (choices.isNotEmpty) ...[
                      section('当前选项'),
                      for (final choice in choices)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 2, right: 8),
                                child: Icon(
                                  Icons.arrow_right_rounded,
                                  size: 18,
                                ),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      choice.option ?? '',
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                    if ((choice.condition ?? '').isNotEmpty)
                                      Text(
                                        '条件：${choice.condition}',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: theme.colorScheme.outline,
                                            ),
                                      ),
                                    if ((choice.platformAction ?? '')
                                        .isNotEmpty)
                                      Text(
                                        '${choice.platformAction}',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: theme.colorScheme.outline,
                                            ),
                                      ),
                                    Text(
                                      '目标：edge ${choice.id ?? '-'}'
                                      ' / cid ${choice.cid ?? '-'}',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: theme.colorScheme.outline,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (choice.isDefault == 1)
                                Text(
                                  '默认',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                    section('隐藏变量'),
                    if (hiddenVars.isEmpty)
                      Text(
                        '无',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.outline,
                        ),
                      )
                    else
                      for (final variable in hiddenVars)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            '${variable.name ?? variable.idV2 ?? variable.id ?? '-'}'
                            '${variable.type == 2 ? '（随机）' : ''}'
                            '：${variables[variable.idV2] ?? variable.value ?? '-'}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                    if (variables.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        '变量键：${variables.keys.join(', ')}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.outline,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
