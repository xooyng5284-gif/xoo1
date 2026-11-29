import 'dart:math' as math;

/// 한 번의 입력 변경. 재생(replay)에 쓰인다.
class EditRecord {
  const EditRecord(this.t, this.start, this.deleted, this.inserted);

  /// 작성 시작부터 경과한 시간(ms)
  final int t;
  final int start;
  final int deleted;
  final String inserted;

  List<Object> toJson() => [t, start, deleted, inserted];

  factory EditRecord.fromJson(List<dynamic> j) =>
      EditRecord(j[0] as int, j[1] as int, j[2] as int, j[3] as String);

  String applyTo(String text) =>
      text.substring(0, start) + inserted + text.substring(start + deleted);
}

/// 작성 결과 분석.
class Analysis {
  const Analysis({
    required this.chars,
    required this.cpm,
    required this.activeMinutes,
    required this.rhythmCv,
    required this.score,
    required this.flags,
  });

  final int chars;
  final int cpm;
  final double activeMinutes;

  /// 입력 간격의 변동계수. 사람은 불규칙해서 값이 크다. 데이터가 적으면 null.
  final double? rhythmCv;
  final int score;
  final List<String> flags;

  bool get verified => score >= 80;

  Map<String, Object?> toJson() => {
    'chars': chars,
    'cpm': cpm,
    'activeMinutes': activeMinutes,
    'rhythmCv': rhythmCv,
    'score': score,
    'flags': flags,
  };

  factory Analysis.fromJson(Map<String, dynamic> j) => Analysis(
    chars: j['chars'] as int,
    cpm: j['cpm'] as int,
    activeMinutes: (j['activeMinutes'] as num).toDouble(),
    rhythmCv: (j['rhythmCv'] as num?)?.toDouble(),
    score: j['score'] as int,
    flags: (j['flags'] as List).cast<String>(),
  );
}

/// 글 한 편을 쓰는 동안의 입력 기록과 판정.
class WritingSession {
  WritingSession({int Function()? clock}) : _clock = clock ?? _stopwatchClock();

  /// 한 번의 변경으로 들어올 수 있는 최대 글자 수.
  /// 키보드 클립보드 버튼처럼 붙여넣기 메뉴를 거치지 않는 삽입도 여기서 걸린다.
  static const burstLimit = 30;

  /// 이 시간보다 오래 멈추면 작성 시간에서 뺀다(생각하는 시간은 속도 계산에 넣지 않음).
  static const idleMs = 5000;

  final int Function() _clock;
  final List<EditRecord> log = [];
  int blockedPastes = 0;
  int bursts = 0;
  int deletions = 0;
  int appLeaves = 0;
  int activeMs = 0;
  int? _lastEdit;

  static int Function() _stopwatchClock() {
    final sw = Stopwatch()..start();
    return () => sw.elapsedMilliseconds;
  }

  /// 텍스트가 [prev]에서 [cur]로 바뀔 때 호출한다.
  /// 허용하면 기록하고 true, 대량 입력이면 기록하지 않고 false.
  bool onChange(String prev, String cur) {
    var s = 0;
    while (s < prev.length && s < cur.length && prev[s] == cur[s]) {
      s++;
    }
    var ep = prev.length, ec = cur.length;
    while (ep > s && ec > s && prev[ep - 1] == cur[ec - 1]) {
      ep--;
      ec--;
    }
    final deleted = ep - s;
    final inserted = cur.substring(s, ec);
    if (deleted == 0 && inserted.isEmpty) return true;

    if (inserted.length > burstLimit) {
      bursts++;
      return false;
    }

    final now = _clock();
    if (_lastEdit != null && now - _lastEdit! < idleMs) {
      activeMs += now - _lastEdit!;
    }
    _lastEdit = now;
    if (deleted > 0) deletions++;
    log.add(EditRecord(now, s, deleted, inserted));
    return true;
  }

  Analysis analyze(String text) {
    final chars = text.replaceAll(RegExp(r'\s'), '').length;
    final minutes = math.max(activeMs / 60000, 1 / 60);
    final cpm = (chars / minutes).round();

    final gaps = <int>[];
    for (var i = 1; i < log.length; i++) {
      final g = log[i].t - log[i - 1].t;
      if (g > 0 && g < 2000) gaps.add(g);
    }
    double? cv;
    if (gaps.length > 30) {
      final mean = gaps.reduce((a, b) => a + b) / gaps.length;
      final variance =
          gaps.map((g) => (g - mean) * (g - mean)).reduce((a, b) => a + b) /
          gaps.length;
      cv = math.sqrt(variance) / mean;
    }

    var score = 100;
    final flags = <String>[];
    if (bursts > 0) {
      score -= math.min(40, bursts * 15);
      flags.add('대량 자동 입력 시도 $bursts회');
    }
    if (blockedPastes > 0) {
      score -= math.min(20, blockedPastes * 5);
      flags.add('붙여넣기 시도 $blockedPastes회');
    }
    if (cv != null && cv < 0.3) {
      score -= 35;
      flags.add('입력 리듬이 기계처럼 일정함');
    }
    if (cpm > 1200) {
      score -= 55;
      flags.add('사람이 낼 수 없는 속도 (분당 $cpm자)');
    } else if (cpm > 700) {
      score -= 25;
      flags.add('비정상적으로 빠른 속도 (분당 $cpm자)');
    }
    if (chars > 300 && deletions == 0) {
      score -= 15;
      flags.add('긴 글인데 수정·삭제가 한 번도 없음');
    }
    if (appLeaves > 10) {
      score -= 10;
      flags.add('작성 중 앱을 $appLeaves회 벗어남');
    }

    return Analysis(
      chars: chars,
      cpm: cpm,
      activeMinutes: double.parse((activeMs / 60000).toStringAsFixed(1)),
      rhythmCv: cv,
      score: math.max(0, score),
      flags: flags,
    );
  }
}
