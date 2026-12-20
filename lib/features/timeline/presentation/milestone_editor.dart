import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/network_photo.dart';
import '../../album/presentation/album_photo_picker.dart';
import '../../profile/application/profile_providers.dart';
import '../application/timeline_providers.dart';
import '../domain/milestone.dart';

/// Add a milestone, or edit/delete an existing one.
Future<void> showMilestoneEditor(BuildContext context, {Milestone? existing}) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MilestoneEditor(existing: existing),
    );

class MilestoneEditor extends ConsumerStatefulWidget {
  const MilestoneEditor({super.key, this.existing});

  final Milestone? existing;

  @override
  ConsumerState<MilestoneEditor> createState() => _MilestoneEditorState();
}

class _MilestoneEditorState extends ConsumerState<MilestoneEditor> {
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _note = TextEditingController(text: widget.existing?.note);
  late DateTime _date = widget.existing?.date ?? DateTime.now();
  late String? _photoUrl = widget.existing?.photoUrl;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1980),
      lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickPhoto() async {
    final url = await pickAlbumPhoto(context);
    if (url != null && mounted) setState(() => _photoUrl = url);
  }

  Future<void> _save() async {
    final coupleId = ref.read(currentCoupleIdProvider);
    final uid = ref.read(currentUidProvider);
    if (coupleId == null || uid == null || _title.text.trim().isEmpty) return;
    final repo = ref.read(timelineRepositoryProvider);
    final nav = Navigator.of(context);
    setState(() => _busy = true);
    final existing = widget.existing;
    final ok = await guarded(
      context,
      () => existing == null
          ? repo.add(coupleId, uid, title: _title.text, date: _date, note: _note.text, photoUrl: _photoUrl)
          : repo.update(coupleId, existing.id, title: _title.text, date: _date, note: _note.text, photoUrl: _photoUrl),
      action: 'save the milestone',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return;
    if (existing == null) ref.read(analyticsProvider).milestoneAdded();
    nav.pop();
  }

  Future<void> _delete() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        title: const Text('Remove this milestone?'),
        content: const Text('It disappears from the timeline for both of you.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Remove')),
        ],
      ),
    );
    final coupleId = ref.read(currentCoupleIdProvider);
    if (sure != true || coupleId == null || !mounted) return;
    final nav = Navigator.of(context);
    final ok = await guarded(context, () => ref.read(timelineRepositoryProvider).delete(coupleId, widget.existing!.id), action: 'remove the milestone');
    if (ok) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final editing = widget.existing != null;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(editing ? 'Edit milestone' : 'New milestone', style: theme.textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _title,
                maxLength: 80,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'What happened?', hintText: 'Our first date'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: AppSpacing.xs),
              OutlinedButton.icon(onPressed: _pickDate, icon: const Icon(Icons.calendar_today_rounded, size: 18), label: Text(DateFormat.yMMMMd().format(_date))),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _note,
                maxLength: 1000,
                minLines: 2,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(label: FittedBox(fit: BoxFit.scaleDown, child: Text('A few words (optional)'))),
              ),
              const SizedBox(height: AppSpacing.xs),
              if (_photoUrl == null)
                OutlinedButton.icon(onPressed: _pickPhoto, icon: const Icon(Icons.photo_library_outlined, size: 18), label: const Text('Add a photo from your albums'))
              else
                Stack(children: [
                  ClipRRect(borderRadius: BorderRadius.circular(AppRadius.card), child: AspectRatio(aspectRatio: 16 / 10, child: NetworkPhoto(url: _photoUrl!, square: 600))),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: IconButton.filledTonal(tooltip: 'Remove photo', onPressed: () => setState(() => _photoUrl = null), icon: const Icon(Icons.close_rounded)),
                  ),
                ]),
              const SizedBox(height: AppSpacing.lg),
              GradientButton(label: editing ? 'Save' : 'Add to timeline', loading: _busy, onPressed: _title.text.trim().isEmpty ? null : _save),
              if (editing) TextButton(onPressed: _busy ? null : _delete, child: const Text('Remove milestone')),
            ],
          ),
        ),
      ),
    );
  }
}
