import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'writing_session.dart';

class Post {
  const Post({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.analysis,
    required this.log,
  });

  final int id;
  final String title;
  final String body;
  final DateTime createdAt;
  final Analysis analysis;
  final List<EditRecord> log;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'createdAt': createdAt.toIso8601String(),
    'analysis': analysis.toJson(),
    'log': log.map((e) => e.toJson()).toList(),
  };

  factory Post.fromJson(Map<String, dynamic> j) => Post(
    id: j['id'] as int,
    title: j['title'] as String,
    body: j['body'] as String,
    createdAt: DateTime.parse(j['createdAt'] as String),
    analysis: Analysis.fromJson(j['analysis'] as Map<String, dynamic>),
    log: (j['log'] as List).map((e) => EditRecord.fromJson(e as List)).toList(),
  );
}

/// 기기 안에만 저장하는 시제품용 저장소.
/// 실제 서비스에서는 서버에 저장하고 서버에서 점수를 다시 계산해야 한다.
class PostStore {
  static const _key = 'handwritten-blog-posts';

  Future<List<Post>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => Post.fromJson(e as Map<String, dynamic>))
          .toList();
    } on FormatException {
      return [];
    }
  }

  Future<void> save(List<Post> posts) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode(posts.map((p) => p.toJson()).toList()),
    );
  }

  Future<void> add(Post post) async => save([post, ...await load()]);

  Future<void> remove(int id) async =>
      save((await load()).where((p) => p.id != id).toList());
}
