import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wander_nova/common_widgets/safe_scaffold_messenger.dart';
import 'package:wander_nova/core/error/api_error.dart';

void main() {
  Future<void> showFrom(WidgetTester tester, SnackBar bar) async {
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => SafeScaffoldMessenger(child: child!),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(bar),
            child: const Text('go'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 750));
  }

  testWidgets('a raw Dio error in a snackbar is replaced', (tester) async {
    await showFrom(
      tester,
      const SnackBar(
        backgroundColor: Colors.red,
        content: Text('This exception was thrown because the response has a status code of 401 and '
            'RequestOptions.validateStatus was configured to throw for this status code.'),
      ),
    );
    expect(find.textContaining('validateStatus'), findsNothing);
    expect(find.text('Something went wrong. Please try again.'), findsOneWidget);
    expect(tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor, Colors.red);
  });

  testWidgets('an Akbar message inside a Row is replaced', (tester) async {
    await showFrom(
      tester,
      const SnackBar(content: Row(children: [Icon(Icons.error), Expanded(child: Text('Akbar API is not working'))])),
    );
    expect(find.textContaining('Akbar'), findsNothing);
    expect(find.text(ApiError.supplierUnavailable), findsOneWidget);
  });

  testWidgets('normal messages are untouched', (tester) async {
    await showFrom(tester, const SnackBar(content: Text('Booking saved')));
    expect(find.text('Booking saved'), findsOneWidget);
  });
}
