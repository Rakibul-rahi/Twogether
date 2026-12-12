import 'dart:async';
import 'dart:ui';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'core/theme/app_theme.dart';
import 'core/notifications/push_service.dart';
import 'core/analytics/analytics.dart';
import 'core/config/firebase_env.dart';
import 'core/errors/error_observer.dart';
import 'core/errors/friendly_error.dart';

Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    final options = firebaseOptionsForEnv;
    await Firebase.initializeApp(options: options);
    // Refuse to run against the wrong project (e.g. a dev flavor with production native config).
    checkFirebaseProject(expected: options.projectId, actual: Firebase.app().options.projectId);
  } catch (e) {
    runApp(_FirebaseMissingApp(error: e));
    return;
  }

  if (!kDebugMode) {
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
    // Handled but unexpected errors (see friendly_error.dart) become non-fatals.
    handledErrorReporter = (error, stack, reason) =>
        unawaited(FirebaseCrashlytics.instance.recordError(error, stack, reason: reason, fatal: false));
  }

  // Collection is off in the manifests; turn it on only if the person allows it (and not in debug).
  await applyStoredAnalyticsPreference();

  registerBackgroundMessageHandler();

  runApp(const ProviderScope(observers: [ErrorLogObserver()], child: CoupleApp()));
}

class _FirebaseMissingApp extends StatelessWidget {
  const _FirebaseMissingApp({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.cloud_off, size: 48),
                const SizedBox(height: 16),
                if (kDebugMode) ...[
                  // Developer help: only in debug builds.
                  const Text('Firebase is not configured yet', style: TextStyle(fontSize: 20)),
                  const SizedBox(height: 8),
                  const Text('Run `flutterfire configure` for this environment (see docs/ENVIRONMENTS.md), then restart the app.',
                      textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  Text('$error', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
                ] else ...[
                  const Text("Couldn't start the app", style: TextStyle(fontSize: 20)),
                  const SizedBox(height: 8),
                  const Text('Please check your connection, then close and reopen the app.', textAlign: TextAlign.center),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
