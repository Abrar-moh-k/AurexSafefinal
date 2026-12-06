import 'package:aurexsafe_customer/core/deep_links/customer_deep_link_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses the aurexsafe reset link and preserves its query values', () {
    final link = CustomerDeepLinkService.parseResetPassword(
      Uri.parse('aurexsafe://reset-password?token=abc123&email=user%40example.com'),
    );

    expect(link, isNotNull);
    expect(link!.email, 'user@example.com');
    expect(link.token, 'abc123');
  });

  test('rejects links with another scheme, route, or missing credentials', () {
    expect(
      CustomerDeepLinkService.parseResetPassword(Uri.parse('https://reset-password?token=x&email=a%40b.com')),
      isNull,
    );
    expect(
      CustomerDeepLinkService.parseResetPassword(Uri.parse('aurexsafe://profile?token=x&email=a%40b.com')),
      isNull,
    );
    expect(
      CustomerDeepLinkService.parseResetPassword(Uri.parse('aurexsafe://reset-password?token=x')),
      isNull,
    );
  });
}
