import 'package:flutter_test/flutter_test.dart';
import 'package:handwritten_blog/src/writing_session.dart';

/// 시계를 직접 조절할 수 있는 세션.
(WritingSession, void Function(int)) fakeSession() {
  var now = 0;
  return (WritingSession(clock: () => now), (int ms) => now += ms);
}

/// 한 글자씩 입력한다. [gap]은 글자마다의 간격(ms)을 돌려준다.
String typeText(
  WritingSession s,
  void Function(int) advance,
  String text,
  int Function(int i) gap, {
  String start = '',
}) {
  var cur = start;
  for (var i = 0; i < text.length; i++) {
    advance(gap(i));
    final next = cur + text[i];
    expect(s.onChange(cur, next), isTrue);
    cur = next;
  }
  return cur;
}

void main() {
  const sample =
      '오늘은 날씨가 정말 좋아서 공원에 산책을 다녀왔다. 바람이 시원했고 사람들도 많았다. '
      '다음에도 또 가고 싶다.';

  test('한 번에 30자 넘게 들어오면 거부하고 기록하지 않는다', () {
    final (s, _) = fakeSession();
    expect(s.onChange('', 'a' * 31), isFalse);
    expect(s.bursts, 1);
    expect(s.log, isEmpty);
    expect(s.onChange('', 'a' * 30), isTrue);
  });

  test('기록을 처음부터 적용하면 최종 글과 같다 (재생)', () {
    final (s, adv) = fakeSession();
    var text = typeText(s, adv, 'hello wrld', (_) => 150);
    // 중간 수정: wrld -> world
    adv(300);
    expect(s.onChange(text, 'hello world'), isTrue);
    text = 'hello world';
    // 앞부분 지우기
    adv(300);
    expect(s.onChange(text, 'world'), isTrue);
    text = 'world';

    var replayed = '';
    for (final e in s.log) {
      replayed = e.applyTo(replayed);
    }
    expect(replayed, text);
    expect(s.deletions, 1);
  });

  test('한글 조합 입력(ㅎ→하→한)도 정상 기록된다', () {
    final (s, adv) = fakeSession();
    for (final (a, b) in [('', 'ㅎ'), ('ㅎ', '하'), ('하', '한')]) {
      adv(120);
      expect(s.onChange(a, b), isTrue);
    }
    expect(s.log.last.applyTo('하'), '한');
  });

  test('사람처럼 불규칙하게 쓰면 인증 점수를 받는다', () {
    final (s, adv) = fakeSession();
    final gaps = [180, 320, 90, 600, 240, 150, 900, 210, 130, 450];
    final text = typeText(s, adv, sample, (i) => gaps[i % gaps.length]);
    final a = s.analyze(text);
    expect(a.score, greaterThanOrEqualTo(80), reason: a.flags.join(', '));
  });

  test('일정한 간격으로 빠르게 입력하면 의심으로 판정한다', () {
    final (s, adv) = fakeSession();
    final text = typeText(s, adv, sample, (_) => 25);
    final a = s.analyze(text);
    expect(a.rhythmCv, lessThan(0.3));
    expect(a.score, lessThan(50));
    expect(a.flags.any((f) => f.contains('속도')), isTrue);
  });

  test('5초 넘게 멈춘 시간은 작성 시간에서 뺀다', () {
    final (s, adv) = fakeSession();
    typeText(s, adv, 'ab', (_) => 1000);
    adv(60000);
    s.onChange('ab', 'abc');
    expect(s.activeMs, 1000);
  });

  test('분석 결과는 저장 후 그대로 복원된다', () {
    final (s, adv) = fakeSession();
    final text = typeText(s, adv, sample, (i) => 100 + (i * 37) % 400);
    final a = s.analyze(text);
    final b = Analysis.fromJson(a.toJson());
    expect(b.score, a.score);
    expect(b.flags, a.flags);
    expect(
      EditRecord.fromJson(s.log.first.toJson()).inserted,
      s.log.first.inserted,
    );
  });
}
