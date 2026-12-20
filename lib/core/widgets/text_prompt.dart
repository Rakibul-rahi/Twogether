import 'package:material_ui/material_ui.dart';

import 'adaptive.dart';

/// Asks for one line of text. Returns it trimmed, or null if cancelled. With [allowEmpty] the
/// confirm button is always enabled (e.g. to clear a caption); otherwise it needs some text.
/// The text controller lives in the dialog's own state, so it outlives the closing animation.
Future<String?> promptText(
  BuildContext context, {
  required String title,
  required String confirm,
  String? initial,
  String? hint,
  int maxLength = 80,
  bool allowEmpty = false,
}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _TextPrompt(title: title, confirm: confirm, initial: initial, hint: hint, maxLength: maxLength, allowEmpty: allowEmpty),
    );

class _TextPrompt extends StatefulWidget {
  const _TextPrompt({required this.title, required this.confirm, this.initial, this.hint, required this.maxLength, required this.allowEmpty});

  final String title;
  final String confirm;
  final String? initial;
  final String? hint;
  final int maxLength;
  final bool allowEmpty;

  @override
  State<_TextPrompt> createState() => _TextPromptState();
}

class _TextPromptState extends State<_TextPrompt> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _ok => widget.allowEmpty || _controller.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
      // On a phone on its side the keyboard leaves little height: give it to the field.
      insetPadding: isShortLandscape(context)
          ? const EdgeInsets.symmetric(horizontal: 40, vertical: 4)
          : null,
        title: Text(widget.title),
        content: TextField(
          controller: _controller,
          autofocus: true,
          maxLength: widget.maxLength,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: widget.hint, hintMaxLines: 2),
          onChanged: (_) => setState(() {}),
          onSubmitted: (v) {
            if (_ok) Navigator.pop(context, v.trim());
          },
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: _ok ? () => Navigator.pop(context, _controller.text.trim()) : null, child: Text(widget.confirm)),
        ],
      );
}
