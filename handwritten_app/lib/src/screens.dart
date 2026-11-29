import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'guarded_text_field.dart';
import 'post_store.dart';
import 'writing_session.dart';

const _minChars = 50;

// ---------------------------------------------------------------- 공통

class ScoreBadge extends StatelessWidget {
  const ScoreBadge(this.score, {super.key});

  final int score;

  @override
  Widget build(BuildContext context) {
    final (label, fg, bg) = score >= 80
        ? ('✔ 직접 작성 인증', const Color(0xFF2F6F4F), const Color(0xFFE3F1E8))
        : score >= 50
        ? ('△ 확인 필요', const Color(0xFFB5651D), const Color(0xFFFBEFE2))
        : ('✖ 의심', const Color(0xFFB3261E), const Color(0xFFFBE4E2));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        '$label $score',
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}

String _formatDate(DateTime d) =>
    '${d.year}.${d.month}.${d.day} ${d.hour.toString().padLeft(2, '0')}:'
    '${d.minute.toString().padLeft(2, '0')}';

// ---------------------------------------------------------------- 목록

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store});

  final PostStore store;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Post>? _posts;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final posts = await widget.store.load();
    if (mounted) setState(() => _posts = posts);
  }

  Future<void> _write() async {
    final published = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => EditorScreen(store: widget.store)),
    );
    if (published == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final posts = _posts;
    return Scaffold(
      appBar: AppBar(title: const Text('✍️ 손글씨 블로그')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _write,
        icon: const Icon(Icons.edit),
        label: const Text('새 글 쓰기'),
      ),
      body: posts == null
          ? const Center(child: CircularProgressIndicator())
          : posts.isEmpty
          ? const Center(child: Text('아직 글이 없어요. 첫 글을 직접 써 보세요.'))
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemCount: posts.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final p = posts[i];
                return Card(
                  child: ListTile(
                    title: Text(
                      p.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${_formatDate(p.createdAt)} · '
                            '${p.analysis.chars}자 · '
                            '작성 ${p.analysis.activeMinutes}분',
                          ),
                          ScoreBadge(p.analysis.score),
                        ],
                      ),
                    ),
                    onTap: () async {
                      final deleted = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) =>
                              PostScreen(post: p, store: widget.store),
                        ),
                      );
                      if (deleted == true) _reload();
                    },
                  ),
                );
              },
            ),
    );
  }
}

// ---------------------------------------------------------------- 작성

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, required this.store, this.session});

  final PostStore store;

  /// 테스트에서 시계를 주입하기 위한 용도.
  final WritingSession? session;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen>
    with WidgetsBindingObserver {
  late final WritingSession _session = widget.session ?? WritingSession();
  final _title = TextEditingController();
  final _body = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _body.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  // 작성 중 다른 앱으로 나가면 센다.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _session.appLeaves++;
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
      );
  }

  void _onPasteBlocked() {
    _session.blockedPastes++;
    _toast('붙여넣기는 사용할 수 없어요. 직접 입력해 주세요.');
    setState(() {});
  }

  bool _onBodyChange(String prev, String cur) {
    final ok = _session.onChange(prev, cur);
    if (!ok) {
      final n = cur.length - prev.length;
      _toast('한 번에 많은 글자($n자)가 들어와 취소했어요. 직접 입력해 주세요.');
    }
    return ok;
  }

  bool _onTitleChange(String prev, String cur) {
    if (cur.length - prev.length > WritingSession.burstLimit) {
      _session.bursts++;
      _toast('제목도 직접 입력해 주세요.');
      return false;
    }
    return true;
  }

  Future<void> _publish() async {
    final title = _title.text.trim();
    final body = _body.text;
    if (title.isEmpty) return _toast('제목을 입력하세요.');
    if (body.replaceAll(RegExp(r'\s'), '').length < _minChars) {
      return _toast('본문을 $_minChars자 이상 써 주세요.');
    }
    final a = _session.analyze(body);
    if (a.score < 50) {
      final go = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('신뢰 점수가 낮아요'),
          content: Text('점수가 ${a.score}점이라 "의심" 표시와 함께 발행돼요. 계속할까요?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('취소'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('발행'),
            ),
          ],
        ),
      );
      if (go != true) return;
    }
    await widget.store.add(
      Post(
        id: DateTime.now().microsecondsSinceEpoch,
        title: title,
        body: body,
        createdAt: DateTime.now(),
        analysis: a,
        log: List.of(_session.log),
      ),
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final a = _session.analyze(_body.text);
    Widget stat(String label, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: Colors.black54),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ],
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('새 글'),
        actions: [
          TextButton(
            key: const Key('publish'),
            onPressed: _publish,
            child: const Text('발행'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GuardedTextField(
            textFieldKey: const Key('title'),
            controller: _title,
            hintText: '제목',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            onChange: _onTitleChange,
            onPasteBlocked: _onPasteBlocked,
          ),
          const SizedBox(height: 12),
          GuardedTextField(
            textFieldKey: const Key('body'),
            controller: _body,
            hintText: '여기에 직접 입력하세요. 붙여넣기는 차단됩니다.',
            maxLines: null,
            minLines: 12,
            onChange: _onBodyChange,
            onPasteBlocked: _onPasteBlocked,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 20,
            runSpacing: 8,
            children: [
              stat('글자 수', '${a.chars}'),
              stat('작성 시간', '${a.activeMinutes}분'),
              stat('속도', '${a.cpm}자/분'),
              stat('수정', '${_session.deletions}'),
              stat('차단된 붙여넣기', '${_session.blockedPastes}'),
              stat('신뢰 점수', '${a.score}'),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- 상세 / 재생

class PostScreen extends StatefulWidget {
  const PostScreen({super.key, required this.post, required this.store});

  final Post post;
  final PostStore store;

  @override
  State<PostScreen> createState() => _PostScreenState();
}

class _PostScreenState extends State<PostScreen> {
  Timer? _timer;
  String? _replayText;
  int _replayIndex = 0;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// 실제 작성 시간을 약 20배속으로 재생한다. 긴 멈춤은 최대 0.4초로 줄인다.
  void _replay() {
    _timer?.cancel();
    final log = widget.post.log;
    setState(() {
      _replayText = '';
      _replayIndex = 0;
    });
    void step() {
      if (!mounted || _replayIndex >= log.length) return;
      setState(() {
        _replayText = log[_replayIndex].applyTo(_replayText!);
        _replayIndex++;
      });
      if (_replayIndex < log.length) {
        final gap = log[_replayIndex].t - log[_replayIndex - 1].t;
        _timer = Timer(Duration(milliseconds: math.min(400, gap ~/ 20)), step);
      }
    }

    step();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: const Text('이 글을 삭제할까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await widget.store.remove(widget.post.id);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.post;
    final a = p.analysis;
    final replaying = _replayText != null && _replayIndex < p.log.length;
    return Scaffold(
      appBar: AppBar(
        title: Text(p.title),
        actions: [
          IconButton(
            onPressed: _delete,
            icon: const Icon(Icons.delete_outline),
            tooltip: '삭제',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${_formatDate(p.createdAt)} · ${a.chars}자 · '
                '작성 ${a.activeMinutes}분 · ${a.cpm}자/분',
              ),
              ScoreBadge(a.score),
            ],
          ),
          if (a.flags.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final f in a.flags)
              Text('• $f', style: const TextStyle(color: Color(0xFFB5651D))),
          ],
          const SizedBox(height: 16),
          SelectableText(p.body, style: const TextStyle(height: 1.6)),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            key: const Key('replay'),
            onPressed: _replay,
            icon: const Icon(Icons.play_arrow),
            label: const Text('작성 과정 재생'),
          ),
          if (_replayText != null)
            Container(
              key: const Key('replayBox'),
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.black12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _replayText! + (replaying ? '▌' : ''),
                style: const TextStyle(height: 1.6),
              ),
            ),
        ],
      ),
    );
  }
}
