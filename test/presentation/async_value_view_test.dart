import 'package:couple/core/backend/backend_client.dart';
import 'package:couple/core/widgets/async_value_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(AsyncValue<String> value, {VoidCallback? onRetry}) => MaterialApp(
      home: Scaffold(body: AsyncValueView<String>(value: value, data: (v) => Text('data: $v'), onRetry: onRetry)),
    );

void main() {
  testWidgets('shows data, and a spinner while loading', (tester) async {
    await tester.pumpWidget(_host(const AsyncData('hello')));
    expect(find.text('data: hello'), findsOneWidget);
    await tester.pumpWidget(_host(const AsyncLoading()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('an error shows a friendly message, never the raw exception', (tester) async {
    const raw = BackendException('Cloudinary signature mismatch: projects/couple-a988a', statusCode: 500);
    await tester.pumpWidget(_host(const AsyncError(raw, StackTrace.empty)));
    expect(find.text('Our server had a problem. Please try again in a moment.'), findsOneWidget);
    expect(find.textContaining('Cloudinary'), findsNothing);
    expect(find.textContaining('couple-a988a'), findsNothing);
    expect(find.textContaining('Exception'), findsNothing);
    expect(find.text('Try again'), findsNothing); // no retry unless the caller provides one
  });

  testWidgets('an error with onRetry offers Try again', (tester) async {
    var retries = 0;
    await tester.pumpWidget(_host(AsyncError(StateError('boom'), StackTrace.empty), onRetry: () => retries++));
    expect(find.text('Something went wrong. Please try again.'), findsOneWidget);
    expect(find.textContaining('boom'), findsNothing);
    await tester.tap(find.text('Try again'));
    expect(retries, 1);
  });
}
