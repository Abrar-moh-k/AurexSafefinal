import 'package:flutter/material.dart';

import '../core/widgets/aurex_bottom_navigation.dart';
import '../features/dashboard/screens/delivery_dashboard_screen.dart';
import '../features/deliveries/screens/available_deliveries_screen.dart';
import '../features/deliveries/screens/delivery_history_screen.dart';
import '../features/earnings/screens/earnings_screen.dart';
import '../features/profile/screens/delivery_profile_screen.dart';
import '../services/delivery_service.dart';

/// Official 5-Tab Bottom Navigation Shell for AurexSafe Delivery:
/// 0) الرئيسية  1) السجل  2) المهام (المركز المرتفع)  3) الأرباح  4) حسابي
/// Uses IndexedStack to preserve tab state and handles deep-link routing from
/// notifications. The centre destination is elevated to the raised button —
/// "المهام" is the delivery rider's most important operational function.
class DeliveryMainShell extends StatefulWidget {
  const DeliveryMainShell({
    super.key,
    required this.service,
    required this.onLoggedOut,
  });

  final DeliveryService service;
  final VoidCallback onLoggedOut;

  @override
  State<DeliveryMainShell> createState() => _DeliveryMainShellState();
}

class _DeliveryMainShellState extends State<DeliveryMainShell> {
  int _currentIndex = 0;

  static const _destinations = <({String label, IconData icon, IconData activeIcon})>[
    (label: 'الرئيسية', icon: Icons.dashboard_outlined, activeIcon: Icons.dashboard_rounded),
    (label: 'السجل', icon: Icons.history_outlined, activeIcon: Icons.history_rounded),
    (label: 'المهام', icon: Icons.local_shipping_outlined, activeIcon: Icons.local_shipping_rounded),
    (label: 'الأرباح', icon: Icons.account_balance_wallet_outlined, activeIcon: Icons.account_balance_wallet_rounded),
    (label: 'حسابي', icon: Icons.person_outline_rounded, activeIcon: Icons.person_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      DeliveryDashboardScreen(
        service: widget.service,
        onLoggedOut: widget.onLoggedOut,
      ),
      DeliveryHistoryScreen(service: widget.service),
      AvailableDeliveriesScreen(service: widget.service),
      EarningsScreen(service: widget.service),
      DeliveryProfileScreen(
        service: widget.service,
        onLoggedOut: widget.onLoggedOut,
      ),
    ];
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
      bottomNavigationBar: AurexBottomNavigationBar(
        // Centre = "المهام" (Tasks/Deliveries), the rider's most critical
        // day-to-day operational function.
        centerIndex: 2,
        selectedIndex: _currentIndex,
        onSelected: (idx) => setState(() => _currentIndex = idx),
        destinations: _destinations,
      ),
    );
  }
}
