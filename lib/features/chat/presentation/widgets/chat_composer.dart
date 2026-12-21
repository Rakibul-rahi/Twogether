import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/mood_theme.dart';
import '../../domain/chat_message.dart';
import '../../../../core/widgets/adaptive.dart';

/// The box at the bottom of the chat: a photo button, a text field that grows to a few lines, and Send.
/// Send is off for blank text, and for text over the limit (counted like the server: UTF-16 code units).
class ChatComposer extends StatefulWidget {
  const ChatComposer({
    super.key,
    required this.onSend,
    required this.onAttach,
    this.partner,
  });

  /// The partner's first name, for the hint ("Message Sara…").
  final String? partner;

  /// Called with the text to send; the box is cleared at once.
  final void Function(String text) onSend;
  final VoidCallback onAttach;

  /// The conversation never gets wider than this, so tablets stay readable.
  static const maxWidth = 720.0;

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  final _text = TextEditingController();

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _canSend =>
      _text.text.trim().isNotEmpty && _text.text.length <= chatMaxText;

  void _send() {
    if (!_canSend) return;
    HapticFeedback.lightImpact();
    final text = _text.text;
    _text.clear();
    widget.onSend(text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = theme.brightness;
    final mood = MoodTheme.of(context);
    final length = _text.text.length;
    final nearLimit = length > chatMaxText - 200;
    final field = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.bubble),
      borderSide: BorderSide(
        color: b == Brightness.dark ? AppColors.darkLine : AppColors.lightLine,
      ),
    );
    return Material(
      color: Colors.transparent,
      child: SafeArea(
        top: false,
        child: Align(
          heightFactor: 1,
          child: Container(
            constraints: const BoxConstraints(maxWidth: ChatComposer.maxWidth),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xs,
              AppSpacing.xs,
              AppSpacing.sm,
              AppSpacing.xs,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (nearLimit)
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.sm),
                      child: Text(
                        '$length / $chatMaxText',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: length > chatMaxText
                              ? theme.colorScheme.error
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    IconButton(
                      tooltip: 'Send a photo',
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      onPressed: widget.onAttach,
                    ),
                    Expanded(
                      child: TextField(
                        controller: _text,
                        minLines: 1,
                        // On its side a phone has little room above the keyboard.
                        maxLines: isShortLandscape(context) ? 2 : 5,
                        textCapitalization: TextCapitalization.sentences,
                        keyboardType: TextInputType.multiline,
                        decoration: InputDecoration(
                          hintText: widget.partner == null
                              ? 'Message'
                              : 'Message ${widget.partner}…',
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm,
                          ),
                          // Rounded like the bubbles above it.
                          border: field,
                          enabledBorder: field,
                          focusedBorder: field.copyWith(
                            borderSide: BorderSide(
                              color: mood.accentFor(b),
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    AnimatedOpacity(
                      opacity: _canSend ? 1 : 0.4,
                      duration: AppMotion.press,
                      child: Semantics(
                        button: true,
                        enabled: _canSend,
                        label: 'Send',
                        excludeSemantics: true,
                        child: GestureDetector(
                          onTap: _canSend ? _send : null,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: mood.accentGradient(b),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              child: Icon(
                                Icons.arrow_upward_rounded,
                                color: mood.onAccent(b),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
