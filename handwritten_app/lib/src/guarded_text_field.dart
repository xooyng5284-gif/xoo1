import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// 붙여넣기 단축키를 가로채기 위한 인텐트.
class _BlockPasteIntent extends Intent {
  const _BlockPasteIntent();
}

/// 붙여넣기·대량 입력을 막는 텍스트 입력창.
///
/// 세 겹으로 막는다.
/// 1. 길게 누르기/우클릭 메뉴에서 "붙여넣기" 버튼을 없앤다.
/// 2. Ctrl/Cmd+V, Shift+Insert 단축키를 가로챈다 (하드웨어 키보드).
/// 3. 입력 변경마다 [onChange]로 검사해서 거부되면 되돌린다.
///    키보드 앱의 클립보드 버튼처럼 메뉴를 거치지 않는 삽입은 여기서 걸린다.
class GuardedTextField extends StatelessWidget {
  const GuardedTextField({
    super.key,
    required this.controller,
    required this.onChange,
    required this.onPasteBlocked,
    this.hintText,
    this.style,
    this.maxLines = 1,
    this.minLines,
    this.textFieldKey,
  });

  final TextEditingController controller;

  /// 변경을 허용하면 true를 돌려준다.
  final bool Function(String prev, String cur) onChange;
  final VoidCallback onPasteBlocked;
  final String? hintText;
  final TextStyle? style;
  final int? maxLines;
  final int? minLines;
  final Key? textFieldKey;

  static const _allowedMenuItems = {
    ContextMenuButtonType.cut,
    ContextMenuButtonType.copy,
    ContextMenuButtonType.selectAll,
  };

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.keyV, control: true):
            _BlockPasteIntent(),
        SingleActivator(LogicalKeyboardKey.keyV, meta: true):
            _BlockPasteIntent(),
        SingleActivator(LogicalKeyboardKey.keyV, control: true, shift: true):
            _BlockPasteIntent(),
        SingleActivator(LogicalKeyboardKey.keyV, meta: true, shift: true):
            _BlockPasteIntent(),
        SingleActivator(LogicalKeyboardKey.insert, shift: true):
            _BlockPasteIntent(),
      },
      child: Actions(
        actions: {
          _BlockPasteIntent: CallbackAction<_BlockPasteIntent>(
            onInvoke: (_) {
              onPasteBlocked();
              return null;
            },
          ),
        },
        child: TextField(
          key: textFieldKey,
          controller: controller,
          style: style,
          maxLines: maxLines,
          minLines: minLines,
          keyboardType: maxLines == 1
              ? TextInputType.text
              : TextInputType.multiline,
          decoration: InputDecoration(
            hintText: hintText,
            border: const OutlineInputBorder(),
          ),
          // 키보드의 추천 단어·자동 수정·학습을 끈다.
          autocorrect: false,
          enableSuggestions: false,
          enableIMEPersonalizedLearning: false,
          smartDashesType: SmartDashesType.disabled,
          smartQuotesType: SmartQuotesType.disabled,
          // 키보드에서 이미지·GIF 등을 넣는 기능은 받지 않는다.
          contentInsertionConfiguration: null,
          contextMenuBuilder: (context, editableTextState) {
            final items = editableTextState.contextMenuButtonItems
                .where((i) => _allowedMenuItems.contains(i.type))
                .toList();
            return AdaptiveTextSelectionToolbar.buttonItems(
              anchors: editableTextState.contextMenuAnchors,
              buttonItems: items,
            );
          },
          inputFormatters: [_GuardFormatter(onChange)],
        ),
      ),
    );
  }
}

class _GuardFormatter extends TextInputFormatter {
  _GuardFormatter(this.accept);

  final bool Function(String prev, String cur) accept;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (oldValue.text == newValue.text) return newValue;
    if (accept(oldValue.text, newValue.text)) return newValue;
    return oldValue.copyWith(composing: TextRange.empty);
  }
}
