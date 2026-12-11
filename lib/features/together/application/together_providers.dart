import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_client.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/utils/dates.dart';
import '../../couple/application/couple_providers.dart';
import '../../profile/application/profile_providers.dart';
import '../data/question_bank.dart';
import '../data/questions_repository.dart';
import '../domain/daily_question.dart';

final questionsRepositoryProvider = Provider<QuestionsRepository>(
  (ref) => QuestionsRepository(ref.watch(firestoreProvider), ref.watch(backendProvider)),
);

final todayKeyProvider = Provider<String>((ref) => utcDateKey());

final todayQuestionTextProvider = Provider<String>((ref) => questionFor(ref.watch(todayKeyProvider)));

final todayQuestionProvider = StreamProvider<DailyQuestion?>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  if (coupleId == null) return Stream.value(null);
  return ref.watch(questionsRepositoryProvider).watchQuestion(coupleId, ref.watch(todayKeyProvider));
});

final myAnswerProvider = StreamProvider<Answer?>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  final uid = ref.watch(currentUidProvider);
  if (coupleId == null || uid == null) return Stream.value(null);
  return ref.watch(questionsRepositoryProvider).watchAnswer(coupleId, ref.watch(todayKeyProvider), uid);
});

/// Only subscribes after the reveal; before that the rules would reject the read.
final partnerAnswerProvider = StreamProvider<Answer?>((ref) {
  final coupleId = ref.watch(currentCoupleIdProvider);
  final partnerId = ref.watch(partnerIdProvider);
  final revealed = ref.watch(todayQuestionProvider).value?.revealed ?? false;
  if (coupleId == null || partnerId == null || !revealed) return Stream.value(null);
  return ref.watch(questionsRepositoryProvider).watchAnswer(coupleId, ref.watch(todayKeyProvider), partnerId);
});
