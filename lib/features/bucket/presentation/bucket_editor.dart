import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/network_photo.dart';
import '../../album/presentation/album_photo_picker.dart';
import '../../profile/application/profile_providers.dart';
import '../application/bucket_providers.dart';
import '../domain/bucket_item.dart';
import '../domain/bucket_logic.dart';
import 'widgets/bucket_icons.dart';

/// Add something to the bucket list, or edit, tick off or remove an item.
Future<void> showBucketEditor(BuildContext context, {BucketItem? existing}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => BucketEditor(existing: existing),
    );

class BucketEditor extends ConsumerStatefulWidget {
  const BucketEditor({super.key, this.existing});

  final BucketItem? existing;

  @override
  ConsumerState<BucketEditor> createState() => _BucketEditorState();
}

class _BucketEditorState extends ConsumerState<BucketEditor> {
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _note = TextEditingController(text: widget.existing?.note);
  late BucketCategory _category =
      widget.existing?.category == BucketCategory.unknown
      ? BucketCategory.places
      : widget.existing?.category ?? BucketCategory.places;
  late final List<String> _photos = [...?widget.existing?.photoUrls];
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _addPhoto() async {
    final url = await pickAlbumPhoto(context);
    if (url != null && mounted && !_photos.contains(url)) {
      setState(() => _photos.add(url));
    }
  }

  Future<void> _save() async {
    final coupleId = ref.read(currentCoupleIdProvider);
    final uid = ref.read(currentUidProvider);
    if (coupleId == null || uid == null || _title.text.trim().isEmpty) return;
    final repo = ref.read(bucketRepositoryProvider);
    final nav = Navigator.of(context);
    setState(() => _busy = true);
    final existing = widget.existing;
    final ok = await guarded(
      context,
      () => existing == null
          ? repo.add(
              coupleId,
              uid,
              title: _title.text,
              category: _category,
              note: _note.text,
              photoUrls: _photos,
            )
          : repo.update(
              coupleId,
              existing.id,
              title: _title.text,
              category: _category,
              note: _note.text,
              photoUrls: _photos,
            ),
      action: 'save that',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return;
    if (existing == null) {
      ref
          .read(analyticsProvider)
          .bucketItemAdded(category: _category.analyticsLabel);
    }
    nav.pop();
  }

  Future<void> _toggleDone() async {
    final item = widget.existing!;
    final coupleId = ref.read(currentCoupleIdProvider);
    final uid = ref.read(currentUidProvider);
    if (coupleId == null || uid == null) return;
    final nav = Navigator.of(context);
    final done = !item.done;
    setState(() => _busy = true);
    final ok = await guarded(
      context,
      () => ref
          .read(bucketRepositoryProvider)
          .setDone(coupleId, item.id, uid, done: done),
      action: done ? 'tick that off' : 'put that back',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return;
    if (done) ref.read(analyticsProvider).bucketItemDone();
    nav.pop();
  }

  Future<void> _delete() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        title: const Text('Remove this from the list?'),
        content: const Text('It disappears for both of you.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    final coupleId = ref.read(currentCoupleIdProvider);
    if (sure != true || coupleId == null || !mounted) return;
    final nav = Navigator.of(context);
    final ok = await guarded(
      context,
      () => ref
          .read(bucketRepositoryProvider)
          .delete(coupleId, widget.existing!.id),
      action: 'remove that',
    );
    if (ok) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final existing = widget.existing;
    final editing = existing != null;
    final ideas = bucketIdeas[_category] ?? const [];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.xs,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                editing ? 'Edit' : 'Add to our bucket list',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.xs,
                children: [
                  for (final c in BucketCategory.pickable)
                    ChoiceChip(
                      avatar: Icon(bucketIcon(c), size: 18),
                      label: Text(c.label),
                      selected: _category == c,
                      onSelected: (_) => setState(() => _category = c),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _title,
                maxLength: 80,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('What do you want to do?'),
                  ),
                  hintText: 'Watch the sunrise from a mountain',
                  hintMaxLines: 3,
                ),
                onChanged: (_) => setState(() {}),
              ),
              if (!editing && _title.text.trim().isEmpty)
                Wrap(
                  spacing: AppSpacing.xs,
                  children: [
                    for (final idea in ideas)
                      ActionChip(
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(idea),
                        ),
                        onPressed: () => setState(() => _title.text = idea),
                      ),
                  ],
                ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: _note,
                maxLength: 500,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('A few words (optional)'),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              _Photos(
                urls: _photos,
                onAdd: _photos.length >= bucketMaxPhotos ? null : _addPhoto,
                onRemove: (u) => setState(() => _photos.remove(u)),
              ),
              const SizedBox(height: AppSpacing.lg),
              GradientButton(
                label: editing ? 'Save' : 'Add to the list',
                loading: _busy,
                onPressed: _title.text.trim().isEmpty ? null : _save,
              ),
              if (editing) ...[
                const SizedBox(height: AppSpacing.xs),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _toggleDone,
                  icon: Icon(
                    existing.done
                        ? Icons.undo_rounded
                        : Icons.check_circle_outline_rounded,
                  ),
                  label: Text(existing.done ? 'Not done yet' : 'We did it!'),
                ),
                TextButton(
                  onPressed: _busy ? null : _delete,
                  child: const Text('Remove from the list'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Photos extends StatelessWidget {
  const _Photos({
    required this.urls,
    required this.onAdd,
    required this.onRemove,
  });

  final List<String> urls;
  final VoidCallback? onAdd;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (urls.isNotEmpty)
        SizedBox(
          height: 84,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: urls.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
            itemBuilder: (_, i) => Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.input),
                  child: SizedBox.square(
                    dimension: 84,
                    child: NetworkPhoto(url: urls[i], square: 240),
                  ),
                ),
                Positioned(
                  top: 0,
                  right: 0,
                  child: IconButton.filledTonal(
                    tooltip: 'Remove photo',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => onRemove(urls[i]),
                    icon: const Icon(Icons.close_rounded, size: 16),
                  ),
                ),
              ],
            ),
          ),
        ),
      OutlinedButton.icon(
        onPressed: onAdd,
        icon: const Icon(Icons.photo_library_outlined, size: 18),
        label: Text(
          onAdd == null
              ? 'Up to $bucketMaxPhotos photos'
              : 'Add a photo from your albums',
        ),
      ),
    ],
  );
}
