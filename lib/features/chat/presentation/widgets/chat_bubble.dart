import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/contrast.dart';
import '../../../../core/theme/mood_theme.dart';
import '../../../../core/widgets/network_photo.dart';
import '../../domain/chat_item.dart';
import '../../domain/chat_message.dart';
import '../chat_format.dart';

/// The look of my bubbles: the mood gradient, nudged darker (or lighter) just far enough that text on it reads at
/// 4.5:1 (the accent is tuned for button labels, which are bigger than message text).
({LinearGradient gradient, Color text}) myBubbleStyle(
  MoodTheme mood,
  Brightness b,
) {
  final text = mood.onAccent(b);
  final toward = text.computeLuminance() > 0.5 ? Colors.black : Colors.white;
  Color readable(Color c) {
    var out = c;
    for (
      var i = 0;
      i < 40 &&
          contrastRatio(
                Color.alphaBlend(text.withValues(alpha: 0.9), out),
                out,
              ) <
              4.5;
      i++
    ) {
      out = Color.lerp(out, toward, 0.05)!;
    }
    return out;
  }

  final base = mood.accentGradient(b);
  return (
    gradient: LinearGradient(
      begin: base.begin,
      end: base.end,
      colors: [for (final c in base.colors) readable(c)],
    ),
    text: text,
  );
}

/// One message: my messages on the right in the mood colour, theirs on the left on a soft surface. Shows the
/// time, where it is on its way (sending, sent, not sent with Retry and Delete), and "Seen" under my last read one.
class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.item,
    required this.mine,
    required this.who,
    this.seen = false,
    this.joinsPrevious = false,
    this.onLongPress,
    this.onOpenPhoto,
    this.onRetry,
    this.onDiscard,
  });

  final ChatItem item;
  final bool mine;

  /// "You" or the partner's first name, for screen readers.
  final String who;

  /// "Seen" is drawn under this message.
  final bool seen;

  /// The message above (older) is from the same person: tighter spacing.
  final bool joinsPrevious;
  final VoidCallback? onLongPress;
  final VoidCallback? onOpenPhoto;
  final VoidCallback? onRetry;
  final VoidCallback? onDiscard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final b = theme.brightness;
    final mood = MoodTheme.of(context);
    final mineStyle = myBubbleStyle(mood, b);
    final fg = mine ? mineStyle.text : theme.colorScheme.onSurface;
    final muted = mine
        ? mineStyle.text.withValues(alpha: 0.9)
        : theme.colorScheme.onSurfaceVariant;
    final surface = b == Brightness.dark
        ? theme.colorScheme.surfaceContainerHigh
        : theme.colorScheme.surfaceContainerLowest;
    final radius = BorderRadius.only(
      topLeft: const Radius.circular(AppRadius.card),
      topRight: const Radius.circular(AppRadius.card),
      bottomLeft: Radius.circular(mine ? AppRadius.card : AppSpacing.xxs),
      bottomRight: Radius.circular(mine ? AppSpacing.xxs : AppRadius.card),
    );
    final isPhoto = item.kind == ChatMessageKind.photo;
    final failed = item.state == SendState.notSent;
    final time = item.createdAt;

    final footer = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          failed
              ? 'Not sent'
              : (item.state == SendState.sending || time == null
                    ? 'Sending…'
                    : chatTime(time)),
          style: theme.textTheme.labelSmall?.copyWith(
            color: failed ? theme.colorScheme.error : muted,
          ),
        ),
        if (mine) ...[
          const SizedBox(width: AppSpacing.xxs),
          Icon(
            switch (item.state) {
              SendState.sending => Icons.schedule_rounded,
              SendState.sent => Icons.done_rounded,
              SendState.notSent => Icons.error_outline_rounded,
            },
            size: 14,
            color: failed ? theme.colorScheme.error : muted,
          ),
        ],
      ],
    );

    final Widget content = isPhoto
        ? _Photo(item: item, onOpen: onOpenPhoto, footer: footer)
        : Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    item.kind == ChatMessageKind.unknown
                        ? 'This message can\'t be shown in this version of the app.'
                        : (item.text ?? ''),
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: fg,
                      fontStyle: item.kind == ChatMessageKind.unknown
                          ? FontStyle.italic
                          : null,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                footer,
              ],
            ),
          );

    final bubble = DecoratedBox(
      decoration: BoxDecoration(
        gradient: mine && !isPhoto ? mineStyle.gradient : null,
        color: mine && !isPhoto ? null : surface,
        borderRadius: radius,
        boxShadow: isPhoto ? null : AppShadows.soft(b),
      ),
      child: ClipRRect(borderRadius: radius, child: content),
    );

    final status = item.state == SendState.notSent
        ? Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xxs),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(onPressed: onRetry, child: const Text('Retry')),
                TextButton(onPressed: onDiscard, child: const Text('Delete')),
              ],
            ),
          )
        : seen
        ? Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.xxs,
              right: AppSpacing.xs,
            ),
            child: Text(
              'Seen',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        : const SizedBox.shrink();

    final label = StringBuffer('$who, ')
      ..write(time == null ? 'sending' : chatTime(time))
      ..write(': ')
      ..write(isPhoto ? 'photo' : (item.text ?? ''))
      ..write(switch (item.state) {
        SendState.sending when mine => '. Sending',
        SendState.notSent => '. Not sent',
        _ => seen ? '. Seen' : '',
      });

    return Padding(
      padding: EdgeInsets.only(
        top: joinsPrevious ? AppSpacing.xxs : AppSpacing.sm,
      ),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.78,
          ),
          child: Column(
            crossAxisAlignment: mine
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              Semantics(
                label: label.toString(),
                excludeSemantics: true,
                onLongPress: onLongPress,
                onTap: isPhoto ? onOpenPhoto : null,
                child: GestureDetector(onLongPress: onLongPress, child: bubble),
              ),
              status,
            ],
          ),
        ),
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({
    required this.item,
    required this.onOpen,
    required this.footer,
  });

  final ChatItem item;
  final VoidCallback? onOpen;
  final Widget footer;

  @override
  Widget build(BuildContext context) {
    final w = item.width, h = item.height;
    final ratio = (w != null && h != null && w > 0 && h > 0 ? w / h : 1.0)
        .clamp(0.6, 1.6);
    final local = item.localPath;
    final url = item.mediaUrl;
    final Widget image = local != null
        ? Image.file(
            File(local),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) =>
                const Center(child: Icon(Icons.broken_image_outlined)),
          )
        : url != null
        ? NetworkPhoto(url: url, fitWidth: 800)
        : const SizedBox.shrink();
    return GestureDetector(
      onTap: onOpen,
      child: SizedBox(
        width: 260,
        child: AspectRatio(
          aspectRatio: ratio,
          child: Stack(
            fit: StackFit.expand,
            children: [
              image,
              if (item.state == SendState.sending && local != null)
                const ColoredBox(
                  color: Color(0x66000000),
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              Positioned(
                right: AppSpacing.xs,
                bottom: AppSpacing.xs,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0x99000000),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: 2,
                    ),
                    child: DefaultTextStyle.merge(
                      style: const TextStyle(color: Colors.white),
                      child: IconTheme.merge(
                        data: const IconThemeData(color: Colors.white),
                        child: footer,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
