import 'package:flutter_test/flutter_test.dart';
import 'package:aurexsafe_admin/admin_main.dart';

void main() {
  testWidgets('Admin entrypoint builds', (tester) async {
    await tester.pumpWidget(const AurexSafeAdminApp());

    expect(find.byType(AurexSafeAdminApp), findsOneWidget);
  });
}
