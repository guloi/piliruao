import 'package:PiliPlus/grpc/bilibili/main/community/reply/v1.pb.dart'
    show MainListReply, ReplyInfo;
import 'package:PiliPlus/grpc/bilibili/main/community/reply/v1.pbenum.dart'
    show Mode;
import 'package:PiliPlus/grpc/reply.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:material_ui/material_ui.dart';

/// FVP 页的简化评论区：只列主楼，不展开楼中楼。
///
/// 原评论页依赖 [VideoDetailController] 和整套 ReplyController；FVP 内核不创建
/// media_kit 控制器，所以这里直接走 ReplyGrpc 的最小只读实现。
class FvpComments extends StatefulWidget {
  const FvpComments({super.key, required this.oid, required this.type});

  final int oid;
  final int type;

  @override
  State<FvpComments> createState() => _FvpCommentsState();
}

class _FvpCommentsState extends State<FvpComments> {
  late Future<LoadingState<MainListReply>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<LoadingState<MainListReply>> _load() {
    if (widget.oid <= 0) {
      return Future.value(const Error('缺少评论 oid'));
    }
    return ReplyGrpc.mainList(
      type: widget.type,
      oid: widget.oid,
      mode: Mode.MAIN_LIST_HOT,
      offset: null,
    );
  }

  void _retry() {
    setState(() => _future = _load());
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<LoadingState<MainListReply>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snapshot.data;
        if (data is! Success<MainListReply>) {
          final message = data is Error ? data.errMsg : '评论加载失败';
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(message ?? '评论加载失败'),
                const SizedBox(height: 8),
                TextButton(onPressed: _retry, child: const Text('重试')),
              ],
            ),
          );
        }
        final replies = data.response.replies;
        if (replies.isEmpty) {
          return const Center(child: Text('暂无评论'));
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          itemCount: replies.length,
          separatorBuilder: (_, _) => const Divider(height: 18),
          itemBuilder: (context, index) => _ReplyItem(reply: replies[index]),
        );
      },
    );
  }
}

class _ReplyItem extends StatelessWidget {
  const _ReplyItem({required this.reply});

  final ReplyInfo reply;

  @override
  Widget build(BuildContext context) {
    final name = reply.member.name;
    final message = reply.content.message;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 16,
          child: Text(
            name.isEmpty ? '?' : name.substring(0, 1),
            style: const TextStyle(fontSize: 13),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                message,
                maxLines: 6,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, height: 1.45),
              ),
              if (reply.like.toInt() > 0) ...[
                const SizedBox(height: 3),
                Text(
                  '${reply.like.toInt()} 赞',
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.outline,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
