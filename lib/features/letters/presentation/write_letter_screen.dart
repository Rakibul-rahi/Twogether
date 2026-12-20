import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/errors/friendly_error.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../application/letters_providers.dart';
import '../domain/letter.dart';
import '../../../core/widgets/screen_body.dart';

const _moodPrompts = [
  'Open when you miss me',
  'Open when you can\'t sleep',
  'Open when you need a laugh',
  'Open when you\'ve had a bad day',
  'Open when you\'re proud of yourself',
];

class WriteLetterScreen extends ConsumerStatefulWidget {
  const WriteLetterScreen({super.key});

  @override
  ConsumerState<WriteLetterScreen> createState() => _WriteLetterScreenState();
}

class _WriteLetterScreenState extends ConsumerState<WriteLetterScreen> {
  final _title = TextEditingController(text: _moodPrompts.first);
  final _body = TextEditingController();
  UnlockType _unlockType = UnlockType.mood;
  DateTime? _unlockAt;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final coupleId = ref.read(currentCoupleIdProvider);
    final uid = ref.read(currentUidProvider);
    final partnerId = ref.read(partnerIdProvider);
    if (coupleId == null || uid == null || partnerId == null) return;
    if (_title.text.trim().isEmpty) return showSnack(context, 'Give the envelope a title');
    if (_body.text.trim().isEmpty) return showSnack(context, 'Write something first');
    if (_unlockType == UnlockType.date && _unlockAt == null) return showSnack(context, 'Pick an unlock date');

    setState(() => _busy = true);
    try {
      await ref.read(lettersRepositoryProvider).write(
            coupleId: coupleId,
            authorId: uid,
            recipientId: partnerId,
            title: _title.text.trim(),
            body: _body.text.trim(),
            unlockType: _unlockType,
            unlockAt: _unlockAt,
          );
      ref.read(analyticsProvider).letterSent(unlockType: _unlockType.name);
      if (mounted) context.pop();
    } catch (e, st) {
      logHandledError(e, st);
      if (mounted) showSnack(context, friendlyError(e, action: 'send your letter'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('New letter'),
        actions: [TextButton(onPressed: _busy ? null : _send, child: const Text('Seal & send'))],
      ),
      body: ScreenBody(
        padding: const EdgeInsets.symmetric(vertical: 16),
        children: [
          SegmentedButton<UnlockType>(
            segments: const [
              ButtonSegment(value: UnlockType.mood, label: Text('Open when…'), icon: Icon(Icons.favorite_border)),
              ButtonSegment(value: UnlockType.date, label: Text('On a date'), icon: Icon(Icons.event)),
            ],
            selected: {_unlockType},
            onSelectionChanged: (s) => setState(() => _unlockType = s.first),
          ),
          const SizedBox(height: 16),
          if (_unlockType == UnlockType.mood)
            Wrap(
              spacing: 8,
              children: [
                for (final p in _moodPrompts)
                  ActionChip(label: FittedBox(fit: BoxFit.scaleDown, child: Text(p)), onPressed: () => setState(() => _title.text = p)),
              ],
            )
          else
            OutlinedButton.icon(
              icon: const Icon(Icons.event),
              label: Text(_unlockAt == null ? 'Pick unlock date' : DateFormat.yMMMMd().format(_unlockAt!)),
              onPressed: () async {
                final now = DateTime.now();
                final d = await showDatePicker(context: context, firstDate: now, lastDate: now.add(const Duration(days: 3650)));
                if (d != null) setState(() => _unlockAt = d);
              },
            ),
          const SizedBox(height: 16),
          TextField(
            controller: _title,
            maxLength: 120, // matches firestore.rules
            decoration: const InputDecoration(labelText: 'Envelope title'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _body,
            minLines: 10,
            maxLines: null,
            maxLength: 20000, // matches firestore.rules
            buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
            decoration: const InputDecoration(hintText: 'Dear…', alignLabelWithHint: true),
          ),
        ],
      ),
    );
  }
}
