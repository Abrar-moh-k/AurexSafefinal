import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../services/platform_health_service.dart';

/// Platform Health: live status of the API, database, cache, storage, queue,
/// AI engine and security configuration. Every value is measured server side.
class PlatformHealthScreen extends StatefulWidget {
  const PlatformHealthScreen({super.key});

  @override
  State<PlatformHealthScreen> createState() => _PlatformHealthScreenState();
}

class _PlatformHealthScreenState extends State<PlatformHealthScreen> {
  final PlatformHealthService _service = PlatformHealthService();

  bool _loading = true;
  String? _error;
  PlatformHealthReport? _report;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final PlatformHealthReport report = await _service.fetch();
      if (!mounted) return;
      setState(() {
        _report = report;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _report == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _report == null) {
      return _ErrorState(message: _error!, onRetry: _load);
    }
    final PlatformHealthReport? report = _report;
    if (report == null) {
      return _ErrorState(message: 'لا توجد بيانات صحة منصة.', onRetry: _load);
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool compact = constraints.maxWidth < 700;
          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(compact ? 14 : 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _header(context, report, compact),
                const SizedBox(height: 16),
                _overallBanner(context, report),
                if (report.warnings.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 16),
                  _warningsPanel(context, report),
                ],
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: <Widget>[
                    for (final PlatformHealthCheck check in report.checks)
                      SizedBox(
                        width: compact
                            ? constraints.maxWidth - 28
                            : (constraints.maxWidth - 60) / 2,
                        child: _checkCard(context, check),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'آخر فحص: ${_formatDateTime(report.checkedAt)} · تُقاس القيم مباشرة من الخادم ولا تُخزَّن.',
                  style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _header(BuildContext context, PlatformHealthReport report, bool compact) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'صحة المنصة',
                style: TextStyle(
                  fontSize: compact ? 20 : 24,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'حالة الخدمات وقاعدة البيانات والطابور ومحرك الذكاء الاصطناعي وإعدادات الأمان.',
                style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: 'تحديث',
          onPressed: _loading ? null : _load,
          icon: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh_rounded),
        ),
      ],
    );
  }

  Widget _overallBanner(BuildContext context, PlatformHealthReport report) {
    final Color color = _statusColor(report.status);
    final String label = switch (report.status) {
      'ok' => 'كل الأنظمة تعمل',
      'degraded' => 'النظام يعمل مع تحذيرات',
      _ => 'خلل في أحد الأنظمة',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            report.status == 'ok' ? Icons.check_circle_outline : Icons.warning_amber_rounded,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontWeight: FontWeight.w800, color: color),
            ),
          ),
          Text(
            '${report.checks.where((PlatformHealthCheck check) => check.isOk).length}/${report.checks.length}',
            style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _warningsPanel(BuildContext context, PlatformHealthReport report) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(AppColors.error).withOpacity(0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(AppColors.error).withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Row(
            children: <Widget>[
              Icon(Icons.report_gmailerrorred_rounded, color: Color(AppColors.error), size: 18),
              SizedBox(width: 8),
              Text('تنبيهات تحتاج إجراء', style: TextStyle(fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 8),
          for (final PlatformHealthCheck warning in report.warnings)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('• ${warning.label}: ${warning.message}', style: const TextStyle(fontSize: 12.5)),
            ),
        ],
      ),
    );
  }

  Widget _checkCard(BuildContext context, PlatformHealthCheck check) {
    final Color color = _statusColor(check.status);
    final List<MapEntry<String, dynamic>> details = check.details.entries.toList();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? Theme.of(context).colorScheme.surfaceContainerHighest
            : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  check.label,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                _statusLabel(check.status),
                style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(check.message, style: const TextStyle(fontSize: 12.5, height: 1.5)),
          if (details.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final MapEntry<String, dynamic> entry in details)
                  if (entry.value != null && entry.value.toString().isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(
                        '${_detailLabel(entry.key)}: ${_formatValue(entry.value)}',
                        style: const TextStyle(fontSize: 10.5),
                      ),
                    ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'ok':
        return const Color(AppColors.success);
      case 'down':
        return const Color(AppColors.error);
      default:
        return const Color(0xFFB7791F);
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'ok':
        return 'سليم';
      case 'down':
        return 'متوقف';
      default:
        return 'تحذير';
    }
  }

  String _detailLabel(String key) {
    const Map<String, String> labels = <String, String>{
      'laravel': 'Laravel',
      'php': 'PHP',
      'environment': 'البيئة',
      'timezone': 'المنطقة الزمنية',
      'memory_mb': 'الذاكرة',
      'driver': 'المشغّل',
      'latency_ms': 'الاستجابة',
      'pending_migrations': 'ترحيلات معلقة',
      'store': 'المخزن',
      'disk': 'القرص',
      'failed_jobs': 'مهام فاشلة',
      'pending_jobs': 'مهام منتظرة',
      'url': 'الرابط',
      'http_status': 'رمز HTTP',
      'issues': 'ملاحظات',
    };
    return labels[key] ?? key;
  }

  String _formatValue(Object? value) {
    if (value is List<dynamic>) return value.isEmpty ? 'لا يوجد' : value.join(' | ');
    if (value is num && value is double) return value.toStringAsFixed(2);
    return value?.toString() ?? '-';
  }

  String _formatDateTime(DateTime? value) {
    if (value == null) return '-';
    final String date = '${value.year}-${_two(value.month)}-${_two(value.day)}';
    final String time = '${_two(value.hour)}:${_two(value.minute)}:${_two(value.second)}';
    return '$date $time';
  }

  String _two(int value) => value < 10 ? '0$value' : '$value';
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.monitor_heart_outlined, size: 44, color: Color(AppColors.error)),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 14),
            OutlinedButton(onPressed: onRetry, child: const Text('إعادة المحاولة')),
          ],
        ),
      ),
    );
  }
}
