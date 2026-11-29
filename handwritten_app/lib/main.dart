import 'package:material_ui/material_ui.dart';

import 'src/post_store.dart';
import 'src/screens.dart';

void main() => runApp(HandwrittenBlogApp(store: PostStore()));

class HandwrittenBlogApp extends StatelessWidget {
  const HandwrittenBlogApp({super.key, required this.store});

  final PostStore store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '손글씨 블로그',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF2F6F4F),
        scaffoldBackgroundColor: const Color(0xFFFAFAF7),
      ),
      home: HomeScreen(store: store),
    );
  }
}
