import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../calls/domain/call.dart';
import '../../calls/presentation/call_actions.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/mood_palette.dart';
import '../../../core/theme/mood_theme.dart';
import '../../../core/widgets/access_gate.dart';
import '../../../core/widgets/async_value_view.dart' show showSnack;
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../couple/application/couple_providers.dart';
import '../../mood/application/mood_providers.dart';
import '../../mood/domain/mood.dart';
import '../../profile/application/profile_providers.dart';
import '../application/chat_providers.dart';
import '../domain/chat_item.dart';
import '../domain/chat_message.dart';
import '../../../core/widgets/adaptive.dart';
import '../../../core/widgets/screen_body.dart';
import 'chat_format.dart';
import 'chat_photo_picker.dart';
import 'widgets/chat_bubble.dart';
import 'widgets/chat_composer.dart';
import 'widgets/chat_photo_viewer.dart';

/// The Chat tab: the conversation with your partner, newest at the bottom, with a box to write in.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen>
    with WidgetsBindingObserver {
  final _scroll = ScrollController();
  AppLifecycleState _lifecycle = AppLifecycleState.resumed;
  bool _markQueued = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_maybeLoadOlder);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    setState(() => _lifecycle = state);
  }

  /// Near the top of what is loaded: fetch the next older page.
  void _maybeLoadOlder() {
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    if (p.extentAfter < 400) {
      unawaited(ref.read(chatHistoryProvider.notifier).loadOlder());
    }
  }

  /// Reading means the Chat tab is the one on screen and the app is in the foreground.
  void _markReadWhenSeen(bool visible) {
    if (!visible || _lifecycle != AppLifecycleState.resumed || _markQueued) {
      return;
    }
    _markQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _markQueued = false;
      if (mounted) ref.read(chatActionsProvider).markReadIfUnread();
    });
  }

  Future<void> _attach() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SheetList(
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ],
      ),
    );
    if (source == null || !mounted) return;
    PickedChatPhoto? photo;
    final ok = await guarded(
      context,
      () async => photo = await ref.read(chatPhotoPickerProvider)(source),
      action: 'pick that photo',
    );
    final picked = photo;
    if (!ok || picked == null || !mounted) return;
    if (!await confirmChatPhoto(context, picked.path) || !mounted) return;
    unawaited(
      ref
          .read(chatSendProvider.notifier)
          .sendPhoto(picked.path, width: picked.width, height: picked.height),
    );
  }

  Future<void> _actions(ChatItem item, {required bool mine}) async {
    HapticFeedback.selectionClick();
    final canUnsend = mine && item.state == SendState.sent;
    final copyable =
        item.kind == ChatMessageKind.text && (item.text ?? '').isNotEmpty;
    if (!canUnsend && !copyable) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SheetList(
        children: [
          if (copyable)
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: const Text('Copy'),
              onTap: () => Navigator.pop(ctx, 'copy'),
            ),
          if (canUnsend)
            ListTile(
              leading: const Icon(Icons.undo_rounded),
              title: const Text('Unsend'),
              onTap: () => Navigator.pop(ctx, 'unsend'),
            ),
        ],
      ),
    );
    if (!mounted) return;
    if (choice == 'copy') {
      await Clipboard.setData(ClipboardData(text: item.text!));
      if (mounted) showSnack(context, 'Copied');
    } else if (choice == 'unsend') {
      final sure = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: const Text('Unsend this message?'),
          content: const Text('It will disappear for both of you.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep it'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Unsend'),
            ),
          ],
        ),
      );
      if (sure != true || !mounted) return;
      await guarded(
        context,
        () => ref.read(chatActionsProvider).unsend(item),
        action: 'unsend that message',
      );
    }
  }

  Future<void> _toggleMute() async {
    final muted = ref.read(chatMutedProvider);
    final ok = await guarded(
      context,
      () => ref.read(chatActionsProvider).setMuted(!muted),
      action: muted ? 'turn notifications back on' : 'mute chat',
    );
    if (ok && mounted) {
      showSnack(
        context,
        muted
            ? 'Chat notifications are on again'
            : 'Chat notifications muted. You will still see new messages here.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (ref.watch(accessProvider) != Access.paired) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chat')),
        body: const LockedFeature(
          icon: Icons.chat_bubble_outline_rounded,
          title: 'Chat with your partner',
          description: 'A private place for just the two of you. Pair with your partner to start talking.',
        ),
      );
    }

    final uid = ref.watch(currentUidProvider);
    final partner =
        ref.watch(partnerProfileProvider).value?.firstName ?? 'your partner';
    final partnerMood = ref.watch(partnerMoodProvider);
    final muted = ref.watch(chatMutedProvider);
    final items = ref.watch(chatItemsProvider);
    final history = ref.watch(chatHistoryProvider);
    final seenId = ref.watch(chatSeenMessageIdProvider);
    final visible = TickerMode.valuesOf(context)
        .enabled; // the shell keeps other tabs alive, switched off
    ref.watch(chatUnreadProvider);
    _markReadWhenSeen(visible);

    return Scaffold(
      appBar: AppBar(
        // A hairline under the partner's name, as in the design.
        shape: Border(
          bottom: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(partner),
            if (partnerMood != null)
              _PartnerMoodLine(mood: partnerMood, partner: partner),
            if (muted)
              Text(
                'Notifications muted',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Voice call',
            icon: const Icon(Icons.call_outlined),
            onPressed: () => startCallFromUi(context, ref, CallType.audio),
          ),
          IconButton(
            tooltip: 'Video call',
            icon: const Icon(Icons.videocam_outlined),
            onPressed: () => startCallFromUi(context, ref, CallType.video),
          ),
          IconButton(
            tooltip: muted ? 'Turn notifications on' : 'Mute notifications',
            icon: Icon(
              muted
                  ? Icons.notifications_off_outlined
                  : Icons.notifications_none_rounded,
            ),
            onPressed: _toggleMute,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: items.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => CenteredBody(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      friendlyError(e, action: 'load your messages'),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    GradientButton(
                      label: 'Try again',
                      expanded: false,
                      onPressed: () => ref.invalidate(chatHeadProvider),
                    ),
                  ],
                ),
              ),
              data: (list) => list.isEmpty
                  ? EmptyState(
                      icon: Icons.chat_bubble_outline_rounded,
                      title: 'Say hello',
                      text:
                          'Your first message to $partner will show up here. Only the two of you can see it.',
                    )
                  : _MessageList(
                      items: list,
                      uid: uid ?? '',
                      partner: partner,
                      seenId: seenId,
                      controller: _scroll,
                      loadingOlder: history.loading,
                      olderError: history.error != null,
                      onRetryOlder: () => unawaited(
                        ref
                            .read(chatHistoryProvider.notifier)
                            .loadOlder(retry: true),
                      ),
                      onLongPress: (item, mine) => _actions(item, mine: mine),
                      onOpenPhoto: (item) => openChatPhoto(
                        context,
                        url: item.mediaUrl,
                        localPath: item.localPath,
                      ),
                      onRetry: (id) => unawaited(
                        ref.read(chatSendProvider.notifier).retry(id),
                      ),
                      onDiscard: (id) =>
                          ref.read(chatSendProvider.notifier).discard(id),
                    ),
            ),
          ),
          ChatComposer(
            partner: ref.watch(partnerProfileProvider).value?.firstName,
            onAttach: _attach,
            onSend: (text) =>
                unawaited(ref.read(chatSendProvider.notifier).sendText(text)),
          ),
        ],
      ),
    );
  }
}

class _MessageList extends StatelessWidget {
  const _MessageList({
    required this.items,
    required this.uid,
    required this.partner,
    required this.seenId,
    required this.controller,
    required this.loadingOlder,
    required this.olderError,
    required this.onRetryOlder,
    required this.onLongPress,
    required this.onOpenPhoto,
    required this.onRetry,
    required this.onDiscard,
  });

  final List<ChatItem> items;
  final String uid;
  final String partner;
  final String? seenId;
  final ScrollController controller;
  final bool loadingOlder;
  final bool olderError;
  final VoidCallback onRetryOlder;
  final void Function(ChatItem item, bool mine) onLongPress;
  final void Function(ChatItem item) onOpenPhoto;
  final void Function(String id) onRetry;
  final void Function(String id) onDiscard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    return LayoutBuilder(
      builder: (context, box) {
        final (left, right) = screenSides(
          context,
          box.maxWidth,
          maxWidth: ChatComposer.maxWidth,
        );
        return _list(theme, now, left: left, right: right);
      },
    );
  }

  Widget _list(
    ThemeData theme,
    DateTime now, {
    required double left,
    required double right,
  }) {
    return ListView.builder(
      controller: controller,
      reverse: true, // index 0 is the newest, at the bottom
      padding: EdgeInsets.fromLTRB(left, AppSpacing.xs, right, AppSpacing.sm),
      itemCount: items.length + 1,
      itemBuilder: (context, i) {
        if (i == items.length) {
          // The top of what is loaded.
          if (loadingOlder) {
            return const Padding(
              padding: EdgeInsets.all(AppSpacing.md),
              child: Center(
                child: SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          }
          if (olderError) {
            return Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Center(
                child: TextButton(
                  onPressed: onRetryOlder,
                  child: const Text('Couldn\'t load older messages. Try again'),
                ),
              ),
            );
          }
          return const SizedBox(height: AppSpacing.xs);
        }
        final item = items[i];
        final mine = item.isMine(uid);
        final older = i + 1 < items.length ? items[i + 1] : null;
        final at = item.createdAt ?? now;
        final newDay =
            older == null || !sameChatDay(at, older.createdAt ?? now);
        final bubble = ChatBubble(
          item: item,
          mine: mine,
          who: mine ? 'You' : partner,
          seen: mine && item.id == seenId,
          joinsPrevious:
              older != null && !newDay && older.authorId == item.authorId,
          onLongPress: () => onLongPress(item, mine),
          onOpenPhoto: () => onOpenPhoto(item),
          onRetry: () => onRetry(item.id),
          onDiscard: () => onDiscard(item.id),
        );
        if (!newDay) return bubble;
        final line = MoodPalette.of(context).border;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              // "YESTERDAY" between two hairlines.
              child: Row(
                children: [
                  Expanded(child: Container(height: 1, color: line)),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                    ),
                    child: Text(
                      chatDayLabel(at, now).toUpperCase(),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ),
                  Expanded(child: Container(height: 1, color: line)),
                ],
              ),
            ),
            bubble,
          ],
        );
      },
    );
  }
}

/// Under the partner's name: how they feel, with their mood's icon.
class _PartnerMoodLine extends StatelessWidget {
  const _PartnerMoodLine({required this.mood, required this.partner});

  final Mood mood;
  final String partner;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = MoodTheme.forMood(mood);
    final color = m.ink(theme.brightness);
    return Semantics(
      label: '$partner feels ${mood.label.toLowerCase()}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(m.icon, size: 14, color: color),
          const SizedBox(width: AppSpacing.xxs),
          Flexible(
            child: Text(
              mood.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
