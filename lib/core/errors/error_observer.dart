import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'friendly_error.dart';

/// Logs every provider that fails (stream and future errors that no `catch` sees, such as a
/// `permission-denied` on a live query) through [logHandledError].
final class ErrorLogObserver extends ProviderObserver {
  const ErrorLogObserver();

  @override
  void providerDidFail(ProviderObserverContext context, Object error, StackTrace stackTrace) {
    logHandledError(error, stackTrace, 'provider ${context.provider.name ?? context.provider.runtimeType}');
  }
}
