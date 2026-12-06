import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/auth/session_expiry_controller.dart';
import 'core/deep_links/customer_deep_link_service.dart';
import 'core/notifications/push_notification_service.dart';
import 'core/constants/app_constants.dart';
import 'core/localization/app_locale_controller.dart';
import 'core/localization/app_localizations.dart';
import 'core/routes/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_theme_controller.dart';
import 'features/auth/controllers/splash_controller.dart';
import 'features/auth/forgot_password/screens/customer_forgot_password_screen.dart';
import 'features/auth/register/screens/customer_register_screen.dart';
import 'features/auth/reset_password/screens/customer_reset_password_screen.dart';
import 'features/auth/login/screens/customer_login_screen.dart';
import 'features/auth/screens/splash_screen.dart';
import 'features/categories/screens/categories_screen.dart';
import 'features/home/screens/home_screen.dart';
import 'features/search/screens/search_screen.dart';
import 'features/product_details/screens/product_details_screen.dart';
import 'features/services/screens/service_details_screen.dart';
import 'features/vendor_store/screens/vendor_store_screen.dart';
import 'features/services/screens/request_service_screen.dart';
import 'features/services/screens/service_request_tracking_screen.dart';
import 'features/cart/screens/cart_screen.dart';
import 'features/orders/screens/checkout_screen.dart';
import 'features/orders/screens/order_tracking_screen.dart';
import 'features/orders/screens/my_orders_screen.dart';
import 'features/services/screens/my_service_requests_screen.dart';
import 'features/favorites/screens/favorites_screen.dart';
import 'features/addresses/screens/addresses_screen.dart';
import 'features/reviews/screens/reviews_screen.dart';
import 'features/payment/screens/payment_screen.dart';
import 'features/chat/screens/chat_screen.dart';
import 'features/chatbot/screens/chatbot_screen.dart';
import 'features/complaints/screens/complaint_details_screen.dart';
import 'features/complaints/screens/complaint_screen.dart';
import 'features/notifications/screens/notifications_screen.dart';
import 'features/account/screens/profile_screen.dart';
import 'features/account/screens/settings_screen.dart';
import 'models/marketplace_item.dart';

final GlobalKey<NavigatorState> _customerNavigatorKey = GlobalKey<NavigatorState>();

class AurexSafeAppExample extends StatefulWidget {
  const AurexSafeAppExample({super.key});

  @override
  State<AurexSafeAppExample> createState() => _AurexSafeAppExampleState();
}

class _AurexSafeAppExampleState extends State<AurexSafeAppExample> {
  final CustomerDeepLinkService _deepLinks = CustomerDeepLinkService();

  @override
  void initState() {
    super.initState();
    _deepLinks.start(onLink: _handleResetPasswordLink);
    // Push is optional: when Firebase is not configured for this build the app
    // continues with the HTTP-based inbox instead of failing to start.
    //
    // One shared instance is used everywhere (login + logout also call it), so
    // the FCM token is registered and revoked consistently instead of each
    // caller creating its own object with a stale token cache.
    PushNotificationService.instance.init(onTap: _handlePushTap).then((ready) async {
      if (ready) await PushNotificationService.instance.registerForCurrentUser();
    });
  }

  void _handleResetPasswordLink(ResetPasswordLink link) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final navigator = _customerNavigatorKey.currentState;
      if (navigator == null) return;
      navigator.pushNamedAndRemoveUntil(
        AppRoutes.resetPassword,
        (_) => false,
        arguments: <String, String>{'email': link.email, 'token': link.token},
      );
    });
  }

  @override
  void dispose() {
    _deepLinks.dispose();
    super.dispose();
  }

  /// Routes a tapped notification to the real destination. The backend sends
  /// `data.route` plus `data.reference_type` / `data.reference_id`, and the
  /// fallback mapping below keeps working for older payloads.
  void _handlePushTap(RemoteMessage message) {
    final data = message.data;
    final navigator = _customerNavigatorKey.currentState;
    if (navigator == null) return;

    // Only known in-app routes are honoured: a malformed/forged payload must
    // not be able to push an arbitrary route name.
    const allowedRoutes = <String>{
      AppRoutes.home,
      AppRoutes.notifications,
      AppRoutes.categories,
      AppRoutes.cart,
      AppRoutes.favorites,
      AppRoutes.myOrders,
      AppRoutes.myServiceRequests,
      AppRoutes.orderTracking,
      AppRoutes.serviceRequestTracking,
      AppRoutes.complaint,
      AppRoutes.complaintDetails,
      AppRoutes.chat,
      AppRoutes.chatbot,
      AppRoutes.settings,
      AppRoutes.profile,
    };

    final route = data['route']?.toString();
    if (route != null && route.isNotEmpty && allowedRoutes.contains(route)) {
      navigator.pushNamed(route, arguments: _parseArguments(data['route_arguments']));
      return;
    }

    final referenceId = int.tryParse(data['reference_id']?.toString() ?? '');
    switch (data['reference_type']?.toString()) {
      case 'order':
        if (referenceId != null) navigator.pushNamed(AppRoutes.orderTracking, arguments: referenceId);
        break;
      case 'service_request':
        if (referenceId != null) navigator.pushNamed(AppRoutes.serviceRequestTracking, arguments: referenceId);
        break;
      case 'complaint':
        if (referenceId != null) navigator.pushNamed(AppRoutes.complaintDetails, arguments: referenceId);
        break;
      case 'chat':
        navigator.pushNamed(AppRoutes.chat, arguments: {'threadId': referenceId, 'vendorId': 0});
        break;
      default:
        navigator.pushNamed(AppRoutes.notifications);
    }
  }

  dynamic _parseArguments(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    // The backend may send a JSON object or a plain scalar.
    final trimmed = raw.trim();
    if (!trimmed.startsWith('{') && !trimmed.startsWith('[')) {
      return int.tryParse(trimmed) ?? trimmed;
    }
    try {
      return jsonDecode(trimmed);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        AppThemeController.instance,
        AppLocaleController.instance,
        SessionExpiryController.instance,
      ]),
      builder: (context, _) {
        if (SessionExpiryController.instance.isExpired) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final navigator = _customerNavigatorKey.currentState;
            if (navigator == null) return;
            SessionExpiryController.instance.reset();
            navigator.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
          });
        }
        return MaterialApp(
        debugShowCheckedModeBanner: false,
        title: AppConstants.appName,
        navigatorKey: _customerNavigatorKey,
        locale: AppLocaleController.instance.locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        themeMode: AppThemeController.instance.themeMode,
        builder: (context, child) => AppThemeController.instance.applyTextScale(
          context,
          Directionality(
            textDirection: AppLocaleController.instance.isArabic ? TextDirection.rtl : TextDirection.ltr,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        initialRoute: AppRoutes.splash,
        routes: {
          AppRoutes.splash: (_) => SplashScreen(
                controller: SplashController(),
              ),
          AppRoutes.login: (_) => CustomerLoginScreen(),
          AppRoutes.register: (_) => CustomerRegisterScreen(),
          AppRoutes.home: (_) => HomeScreen(),
          AppRoutes.categories: (_) => CategoriesScreen(),
          AppRoutes.forgotPassword: (_) => CustomerForgotPasswordScreen(),
          AppRoutes.cart: (_) => CartScreen(),
        },
        onGenerateRoute: (settings) {
          final arguments = settings.arguments;
          final values = arguments is Map ? arguments : const <dynamic, dynamic>{};

          if (settings.name == AppRoutes.favorites) {
            return MaterialPageRoute<void>(settings: settings, builder: (_) => FavoritesScreen());
          }

          if (settings.name == AppRoutes.myOrders) {
            return MaterialPageRoute<void>(settings: settings, builder: (_) => MyOrdersScreen());
          }

          if (settings.name == AppRoutes.myServiceRequests) {
            return MaterialPageRoute<void>(settings: settings, builder: (_) => MyServiceRequestsScreen());
          }

          if (settings.name == AppRoutes.addresses) {
            return MaterialPageRoute<void>(settings: settings, builder: (_) => AddressesScreen());
          }

          if (settings.name == AppRoutes.productDetails) {
            final productId = arguments is MarketplaceItem
                ? arguments.id
                : int.tryParse(values['productId']?.toString() ?? values['id']?.toString() ?? '');
            if (productId == null) return null;
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => ProductDetailsScreen(productId: productId),
            );
          }

          if (settings.name == AppRoutes.resetPassword) {
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => CustomerResetPasswordScreen(
                email: values['email']?.toString() ?? '',
                token: values['token']?.toString() ?? '',
              ),
            );
          }

          if (settings.name == AppRoutes.search) {
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => SearchScreen(
                initialQuery: values['query']?.toString() ?? '',
                initialType: values['type']?.toString() ?? 'all',
                initialCategoryId: values['categoryId'] is num
                    ? (values['categoryId'] as num).toInt()
                    : int.tryParse(values['categoryId']?.toString() ?? ''),
                initialCategoryName: values['categoryName']?.toString(),
              ),
            );
          }

          if (settings.name == AppRoutes.serviceDetails) {
            final serviceId = arguments is MarketplaceItem
                ? arguments.id
                : arguments is num
                    ? arguments.toInt()
                    : int.tryParse(values['serviceId']?.toString() ?? values['id']?.toString() ?? '');
            if (serviceId == null) return null;
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => ServiceDetailsScreen(serviceId: serviceId),
            );
          }

          if (settings.name == AppRoutes.vendorStore) {
            final vendorId = arguments is MarketplaceItem
                ? arguments.id
                : arguments is num
                    ? arguments.toInt()
                    : int.tryParse(values['vendorId']?.toString() ?? values['id']?.toString() ?? '') ?? 0;
            final vendorName = arguments is MarketplaceItem
                ? arguments.name
                : values['vendorName']?.toString() ?? values['name']?.toString();
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => VendorStoreScreen(
                vendorId: vendorId,
                initialVendorName: vendorName,
              ),
            );
          }

          if (settings.name == AppRoutes.requestService) {
            final serviceId = arguments is num
                ? arguments.toInt()
                : int.tryParse(values['serviceId']?.toString() ?? values['id']?.toString() ?? '');
            if (serviceId == null) return null;
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => RequestServiceScreen(serviceId: serviceId),
            );
          }

          if (settings.name == AppRoutes.serviceRequestTracking) {
            final requestId = arguments is num
                ? arguments.toInt()
                : int.tryParse(values['requestId']?.toString() ?? values['id']?.toString() ?? '');
            if (requestId == null) return null;
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => ServiceRequestTrackingScreen(requestId: requestId),
            );
          }

          if (settings.name == AppRoutes.checkout) {
            final cartId = values['cartId'] is num
                ? (values['cartId'] as num).toInt()
                : int.tryParse(values['cartId']?.toString() ?? '');
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => CheckoutScreen(cartId: cartId),
            );
          }

          if (settings.name == AppRoutes.reviews) {
            final itemId = int.tryParse(values['itemId']?.toString() ?? values['id']?.toString() ?? '');
            final type = values['type']?.toString() ?? 'product';
            if (itemId == null) return null;
            return MaterialPageRoute<void>(
                settings: settings,
                builder: (_) => ReviewsScreen(
                    type: type,
                    itemId: itemId,
                    orderId: int.tryParse(values['orderId']?.toString() ?? ''),
                    serviceRequestId: int.tryParse(values['serviceRequestId']?.toString() ?? '')));
          }

          if (settings.name == AppRoutes.payment) {
            final orderId = arguments is num
                ? arguments.toInt()
                : int.tryParse(values['orderId']?.toString() ?? values['id']?.toString() ?? '');
            if (orderId == null) return null;
            final provider = arguments is Map ? arguments['provider']?.toString() ?? 'cash_on_delivery' : 'cash_on_delivery';
            return MaterialPageRoute<void>(settings: settings, builder: (_) => PaymentScreen(orderId: orderId, provider: provider));
          }

          if (settings.name == AppRoutes.orderTracking) {
            final orderId = arguments is num
                ? arguments.toInt()
                : int.tryParse(values['orderId']?.toString() ?? values['id']?.toString() ?? '');
            if (orderId == null) return null;
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => OrderTrackingScreen(orderId: orderId),
            );
          }

          if (settings.name == AppRoutes.chatbot) {
            return MaterialPageRoute<void>(settings: settings, builder: (_) => ChatbotScreen());
          }

          if (settings.name == AppRoutes.notifications) {
            return MaterialPageRoute<void>(settings: settings, builder: (_) => NotificationsScreen());
          }

          if (settings.name == AppRoutes.chat) {
            final vendorId = int.tryParse(values['vendorId']?.toString() ?? '') ?? 0;
            final threadId = int.tryParse(values['threadId']?.toString() ?? '');
            final orderId = int.tryParse(values['orderId']?.toString() ?? '');
            final serviceRequestId = int.tryParse(values['serviceRequestId']?.toString() ?? '');
            if (vendorId == 0 && threadId == null) {
              return MaterialPageRoute<void>(settings: settings, builder: (_) => ChatbotScreen());
            }
            return MaterialPageRoute<void>(
                settings: settings,
                builder: (_) => ChatScreen(
                    vendorId: vendorId, threadId: threadId, orderId: orderId, serviceRequestId: serviceRequestId));
          }

          if (settings.name == AppRoutes.complaint) {
            final orderId = int.tryParse(values['orderId']?.toString() ?? '');
            final serviceRequestId = int.tryParse(values['serviceRequestId']?.toString() ?? '');
            final vendorId = int.tryParse(values['vendorId']?.toString() ?? '');
            return MaterialPageRoute<void>(
                settings: settings,
                builder: (_) => ComplaintScreen(
                      orderId: orderId,
                      serviceRequestId: serviceRequestId,
                      vendorId: vendorId,
                    ));
          }

          if (settings.name == AppRoutes.complaintDetails) {
            final complaintId = arguments is num
                ? arguments.toInt()
                : int.tryParse(values['complaintId']?.toString() ?? values['id']?.toString() ?? '');
            if (complaintId == null) return null;
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => ComplaintDetailsScreen(complaintId: complaintId),
            );
          }

          if (settings.name == AppRoutes.profile) {
            return MaterialPageRoute<void>(settings: settings, builder: (_) => ProfileScreen());
          }

          if (settings.name == AppRoutes.settings) {
            return MaterialPageRoute<void>(settings: settings, builder: (_) => SettingsScreen());
          }

          if (settings.name == AppRoutes.cart) {
            return MaterialPageRoute<void>(settings: settings, builder: (_) => CartScreen());
          }

          return null;
        },
        );
      },
    );
  }
}
