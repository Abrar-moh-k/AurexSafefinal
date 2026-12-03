import 'package:flutter/material.dart';

/// Maps the backend category `icon` key to a Material icon that expresses the
/// real security / safety domain. All icons come from one linear family so the
/// taxonomy reads as a single visual system.
IconData iconForCategory(String key) {
  return switch (key) {
    // Cybersecurity
    'shield_cyber' => Icons.shield_rounded,
    'router_firewall' => Icons.router_rounded,
    'computer' => Icons.computer_rounded,
    'cloud_lock' => Icons.cloud_done_rounded,
    'fingerprint' => Icons.fingerprint_rounded,
    'lock' => Icons.lock_rounded,
    'monitor_heart' => Icons.monitor_heart_rounded,
    'bug_report' => Icons.bug_report_rounded,
    'emergency_alert' => Icons.emergency_rounded,
    'balance' => Icons.balance_rounded,
    'mail' => Icons.mail_rounded,
    'code' => Icons.code_rounded,
    'school' => Icons.school_rounded,
    'backup' => Icons.backup_rounded,
    'memory' => Icons.memory_rounded,
    // Physical security
    'videocam' => Icons.videocam_rounded,
    'alarm' => Icons.alarm_rounded,
    'fence' => Icons.height_rounded,
    'security' => Icons.security_rounded,
    'tv' => Icons.tv_rounded,
    'badge' => Icons.badge_rounded,
    // Safety & protection
    'local_fire_department' => Icons.local_fire_department_rounded,
    'hardware' => Icons.build_rounded,
    'emergency_exit' => Icons.exit_to_app_rounded,
    'factory' => Icons.factory_rounded,
    'medical_services' => Icons.medical_services_rounded,
    // Legacy / generic
    'health_and_safety' => Icons.health_and_safety_rounded,
    'door_front' => Icons.meeting_room_rounded,
    'notifications_active' => Icons.notifications_active_rounded,
    'traffic' => Icons.traffic_rounded,
    'category' => Icons.category_rounded,
    _ => Icons.category_rounded,
  };
}
