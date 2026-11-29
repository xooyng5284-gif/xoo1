# 손글씨 블로그 (Flutter 시제품)

AI가 쓴 글을 붙여넣지 못하게 하고, 사람이 직접 쓴 과정을 기록·증명하는 글쓰기 앱입니다.

## 실행

```bash
flutter pub get
flutter run            # 연결된 안드로이드/iOS 기기 또는 에뮬레이터
flutter test           # 테스트 11개
```

## 기능

| 기능 | 구현 위치 |
|---|---|
| 붙여넣기 메뉴 제거 (길게 누르기·우클릭 메뉴에 잘라내기·복사·전체 선택만 남김) | `lib/src/guarded_text_field.dart` |
| Ctrl/Cmd+V, Shift+Insert 단축키 차단 (하드웨어 키보드) | `lib/src/guarded_text_field.dart` |
| 한 번에 30자 넘게 들어오는 입력 되돌리기 — 키보드 앱의 클립보드 버튼처럼 메뉴를 거치지 않는 삽입도 막음 | `lib/src/writing_session.dart` (`burstLimit`) |
| 키보드 추천 단어·자동 수정·개인화 학습 끄기 | `lib/src/guarded_text_field.dart` |
| 입력 변경을 시간과 함께 모두 기록 | `WritingSession.onChange` |
| 신뢰 점수 (속도, 입력 리듬, 수정 여부, 앱 이탈, 붙여넣기 시도) | `WritingSession.analyze` |
| 작성 과정 재생 (약 20배속) | `lib/src/screens.dart` (`PostScreen`) |
| iOS 서드파티 키보드 금지 — AI 키보드 앱을 쓸 수 없고 아이폰 기본 키보드만 나옴 (Gboard 등 일반 키보드도 함께 막힘) | `ios/Runner/AppDelegate.swift` |
| 안드로이드 화면 분할 금지 | `android/app/src/main/AndroidManifest.xml` (`resizeableActivity="false"`) |

## 아직 없는 것 (실서비스 전에 필요)

- **서버**: 지금은 기기 안(`shared_preferences`)에만 저장하므로 기록과 점수를 조작할 수 있습니다.
  서버에 입력 기록을 보내고, 서버가 점수를 다시 계산해야 합니다.
- **앱 무결성 검증**: iOS App Attest / Android Play Integrity로 "진짜 이 앱에서 쓴 기록"인지 서버가 확인해야 합니다.
- **iOS 글쓰기 도구(Apple Intelligence)**: Flutter 입력창에서 끄는 공식 설정이 아직 없어 막지 못합니다.
  네이티브 쪽 처리가 필요합니다.
- **안드로이드 키보드 속 AI 기능 (갤럭시 AI, Gboard 등)**: 30자 이하로 넣는 경우는 못 막습니다.
  안드로이드는 키보드를 강제로 막을 수 없어서, 현재 키보드를 확인해 허용 목록 밖이면 글쓰기를 막는 방식이 필요합니다.
  (iOS는 서드파티 키보드 금지로 해결. 단, 아이폰 기본 키보드에 들어간 Apple Intelligence 기능은 별개)
- **보고 따라 치기**: 다른 기기에 띄운 글을 옮겨 치는 것은 막을 수 없습니다. 쓰는 방식(멈춤, 수정 패턴) 분석을 더 넣어야 합니다.
- **기준값 조정**: 30자, 분당 700·1,200자, 리듬 0.3 같은 값은 추정치입니다. 실제 사용자 데이터로 맞춰야 합니다.
  특히 영어 스와이프 입력은 단어를 통째로 넣기 때문에 확인이 필요합니다.
