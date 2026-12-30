import 'package:final_project/widgets/status_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(LoadStatus status, {VoidCallback? onRetry}) => MaterialApp(
    home: Scaffold(
      body: StatusView(
        status: status,
        emptyMessage: 'لا توجد بيانات',
        errorMessage: 'فشل التحميل',
        onRetry: onRetry,
        child: const Text('المحتوى'),
      ),
    ),
  );

  testWidgets('loading shows progress indicator', (tester) async {
    await tester.pumpWidget(host(LoadStatus.loading));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('empty shows empty message', (tester) async {
    await tester.pumpWidget(host(LoadStatus.empty));
    expect(find.text('لا توجد بيانات'), findsOneWidget);
  });

  testWidgets('error shows retry action', (tester) async {
    var retried = false;
    await tester.pumpWidget(
      host(LoadStatus.error, onRetry: () => retried = true),
    );
    expect(find.text('فشل التحميل'), findsOneWidget);
    await tester.tap(find.text('إعادة المحاولة'));
    expect(retried, isTrue);
  });

  testWidgets('success shows content', (tester) async {
    await tester.pumpWidget(host(LoadStatus.success));
    expect(find.text('المحتوى'), findsOneWidget);
  });
}
