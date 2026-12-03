import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aurexsafe_customer/core/theme/app_theme.dart';
import 'package:aurexsafe_customer/core/widgets/app_async_state.dart';

/// Widget-level smoke tests that do not require Firebase/secure-storage
/// plugins. The full app shell (`AurexSafeAppExample`) initialises push
/// notifications and secure storage, so it is covered by the manual QA matrix
/// in the delivery report instead of a plugin-less widget test.
void main() {
  testWidgets('async states render in light and dark themes', (tester) async {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(body: AppEmptyState(message: 'لا توجد بيانات')),
        ),
      );
      expect(find.text('لا توجد بيانات'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(body: AppErrorState(message: 'تعذر التحميل')),
        ),
      );
      expect(find.text('تعذر التحميل'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(body: AppLoadingState(message: 'جارٍ التحميل...')),
        ),
      );
      expect(find.text('جارٍ التحميل...'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('theme text scale affects layout without clipping', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        ),
        home: const Scaffold(body: AppEmptyState(message: 'لا توجد عناصر محفوظة في المفضلة')),
      ),
    );

    expect(find.text('لا توجد عناصر محفوظة في المفضلة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
