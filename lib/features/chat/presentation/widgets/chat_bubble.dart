import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/mood_palette.dart';
import '../../../../core/theme/mood_theme.dart';
import '../../../../core/widgets/network_photo.dart';
import '../../domain/chat_item.dart';
import '../../domain/chat_message.dart';
import '../chat_format.dart';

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
    final mineStyle = mood.textFill(b);
    final fg = mine ? mineStyle.text : theme.colorScheme.onSurface;
    final isPhoto = item.kind == ChatMessageKind.photo;
    final failed = item.state == SendState.notSent;
    // On a photo the footer sits on a dark pill.
    final muted = isPhoto
        ? Colors.white
        : mine
        ? mineStyle.text.withValues(alpha: 0.9)
        : theme.colorScheme.onSurfaceVariant;
    final surface = b == Brightness.dark
        ? theme.colorScheme.surfaceContainerHigh
        : theme.colorScheme.surfaceContainerLowest;
    // 20 all round, with the small tail corner on the sender's side.
    final radius = BorderRadius.only(
      topLeft: const Radius.circular(AppRadius.bubble),
      topRight: const Radius.circular(AppRadius.bubble),
      bottomLeft: Radius.circular(
        mine ? AppRadius.bubble : AppRadius.bubbleTail,
      ),
      bottomRight: Radius.circular(
        mine ? AppRadius.bubbleTail : AppRadius.bubble,
      ),
    );
    // Theirs: the raised surface with a hairline. Mine: the mood fill, no line. Flat either way.
    final line = MoodPalette.of(context).border;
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
            color: failed && !isPhoto ? theme.colorScheme.error : muted,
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
            color: failed && !isPhoto ? theme.colorScheme.error : muted,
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
        border: mine || isPhoto || line.a == 0 ? null : Border.all(color: line),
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
      child: FractionallySizedBox(
        widthFactor:
            0.78, // of the conversation, not of the screen: a tablet's is wider
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Align(
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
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
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 260),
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
