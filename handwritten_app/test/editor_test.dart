import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:handwritten_blog/main.dart';
import 'package:handwritten_blog/src/post_store.dart';
import 'package:handwritten_blog/src/screens.dart';
import 'package:handwritten_blog/src/writing_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 사람처럼 불규칙한 입력 간격(ms).
const _humanGaps = [180, 320, 90, 600, 240, 150, 900, 210, 130, 450];

void main() {
  late WritingSession session;
  late int now;

  String? clipboard;

  setUp(() {
    clipboard = null;
    // 테스트 환경에는 실제 클립보드가 없으므로 흉내 낸다.
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          switch (call.method) {
            case 'Clipboard.setData':
              clipboard = (call.arguments as Map)['text'] as String?;
              return null;
            case 'Clipboard.getData':
              return clipboard == null ? null : {'text': clipboard};
            case 'Clipboard.hasStrings':
              return {'value': clipboard != null};
          }
          return null;
        });
    SharedPreferences.setMockInitialValues({});
    now = 0;
    session = WritingSession(clock: () => now);
  });

  Future<void> openEditor(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: EditorScreen(store: PostStore(), session: session),
      ),
    );
  }

  /// 키보드로 한 글자씩 치는 것처럼 입력한다.
  Future<void> typeInto(WidgetTester tester, Key key, String text) async {
    await tester.tap(find.byKey(key));
    await tester.pump();
    final controller = tester.widget<TextField>(find.byKey(key)).controller!;
    for (var i = 0; i < text.length; i++) {
      now += _humanGaps[i % _humanGaps.length];
      final next = controller.text + text[i];
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: next.length),
        ),
      );
      await tester.pump();
    }
  }

  String textOf(WidgetTester tester, Key key) =>
      tester.widget<TextField>(find.byKey(key)).controller!.text;

  testWidgets('Ctrl+V / Cmd+V 붙여넣기는 막히고 횟수가 기록된다', (tester) async {
    clipboard = 'AI가 써 준 아주 긴 글입니다.';
    await openEditor(tester);
    await typeInto(tester, const Key('body'), '직접 쓴 글');

    for (final mod in [
      LogicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.metaLeft,
    ]) {
      await tester.sendKeyDownEvent(mod);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
      await tester.sendKeyUpEvent(mod);
      await tester.pumpAndSettle();
    }

    expect(textOf(tester, const Key('body')), '직접 쓴 글');
    expect(session.blockedPastes, 2);
    expect(find.text('붙여넣기는 사용할 수 없어요. 직접 입력해 주세요.'), findsOneWidget);
  });

  testWidgets('키보드 클립보드 버튼처럼 한 번에 들어온 긴 글은 되돌린다', (tester) async {
    await openEditor(tester);
    await typeInto(tester, const Key('body'), '안녕');
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: '안녕${'가' * 200}',
        selection: const TextSelection.collapsed(offset: 202),
      ),
    );
    await tester.pump();

    expect(textOf(tester, const Key('body')), '안녕');
    expect(session.bursts, 1);
  });

  testWidgets('길게 누르기 메뉴에 붙여넣기 버튼이 없다', (tester) async {
    clipboard = '복사한 글';
    await openEditor(tester);
    await typeInto(tester, const Key('body'), '메뉴 확인용 글');
    await tester.longPress(find.byKey(const Key('body')));
    await tester.pumpAndSettle();

    expect(find.text('Select all'), findsOneWidget); // 메뉴는 떠 있음
    expect(find.text('Paste'), findsNothing);
  });

  testWidgets('직접 써서 발행하면 목록에 인증 배지가 붙고 재생된다', (tester) async {
    final store = PostStore();
    await tester.pumpWidget(HandwrittenBlogApp(store: store));
    await tester.pumpAndSettle();

    // 시계를 주입하기 위해 편집 화면은 직접 띄운다.
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(
      MaterialPageRoute<bool>(
        builder: (_) => EditorScreen(store: store, session: session),
      ),
    );
    await tester.pumpAndSettle();

    await typeInto(tester, const Key('title'), '공원 산책');
    await typeInto(
      tester,
      const Key('body'),
      '오늘은 날씨가 정말 좋아서 공원에 산책을 다녀왔다. 바람이 시원했고 사람들도 많았다. '
      '벤치에 앉아 책을 조금 읽다가 돌아왔다. 다음 주말에도 또 가고 싶다.',
    );
    await tester.tap(find.byKey(const Key('publish')));
    await tester.pumpAndSettle();
    // 발행 후 편집 화면을 닫고 목록을 다시 연다.
    expect(find.byType(EditorScreen), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(HandwrittenBlogApp(store: store));
    await tester.pumpAndSettle();

    expect(find.text('공원 산책'), findsOneWidget);
    expect(find.textContaining('직접 작성 인증'), findsOneWidget);

    await tester.tap(find.text('공원 산책'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('replay')));
    await tester.pump(const Duration(seconds: 30));
    final box = find.descendant(
      of: find.byKey(const Key('replayBox')),
      matching: find.byType(Text),
    );
    expect(tester.widget<Text>(box).data, startsWith('오늘은 날씨가'));
  });
}
