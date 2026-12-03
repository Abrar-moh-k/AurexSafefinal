import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_responsive.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_async_state.dart';
import '../../../core/widgets/aurex_labeled_field.dart';
import '../../../core/widgets/aurex_section_card.dart';
import '../../../models/delivery_model.dart';
import '../../../services/delivery_service.dart';
import '../../documents/screens/documents_screen.dart';
import '../../performance/screens/performance_screen.dart';
import '../../rewards/screens/rewards_screen.dart';
import '../../safety/screens/safety_center_screen.dart';
import '../../settings/screens/delivery_settings_screen.dart';
import '../../shifts/screens/shifts_screen.dart';
import '../../support/screens/support_center_screen.dart';

class DeliveryProfileScreen extends StatefulWidget {
  const DeliveryProfileScreen({
    super.key,
    required this.service,
    required this.onLoggedOut,
  });

  final DeliveryService service;
  final VoidCallback onLoggedOut;

  @override
  State<DeliveryProfileScreen> createState() => _DeliveryProfileScreenState();
}

class _DeliveryProfileScreenState extends State<DeliveryProfileScreen> {
  DeliveryDriverProfile? _profile;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final me = await widget.service.me();
      if (mounted) setState(() => _profile = me);
    } catch (e) {
      if (mounted)
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openEditProfile() async {
    final p = _profile;
    if (p == null) return;
    final nameCtrl = TextEditingController(text: p.name);
    final phoneCtrl = TextEditingController(text: p.phone);
    final emailCtrl = TextEditingController(text: p.email);
    final cityCtrl = TextEditingController(text: p.city ?? '');
    final areaCtrl = TextEditingController(text: p.area ?? '');
    final passCtrl = TextEditingController();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          MediaQuery.viewInsetsOf(ctx).bottom + AppSpacing.lg,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('تعديل البيانات الشخصية',
                  style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.md),
              AurexLabeledField(label: 'الاسم الكامل', controller: nameCtrl),
              const SizedBox(height: AppSpacing.sm),
              AurexLabeledField(
                  label: 'رقم الهاتف',
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone),
              const SizedBox(height: AppSpacing.sm),
              AurexLabeledField(
                  label: 'البريد الإلكتروني',
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                      child: AurexLabeledField(
                          label: 'المدينة', controller: cityCtrl)),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                      child: AurexLabeledField(
                          label: 'المنطقة', controller: areaCtrl)),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              AurexLabeledField(
                label:
                    'كلمة المرور الحالية (مطلوبة فقط عند تغيير البريد أو الهاتف)',
                controller: passCtrl,
                obscureText: true,
              ),
              const SizedBox(height: AppSpacing.md),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('حفظ التعديلات'),
              ),
            ],
          ),
        ),
      ),
    );

    if (saved == true && mounted) {
      try {
        await widget.service.updateProfile(
          name: nameCtrl.text,
          phone: phoneCtrl.text,
          email: emailCtrl.text,
          city: cityCtrl.text,
          area: areaCtrl.text,
          currentPassword: passCtrl.text,
        );
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم تحديث البيانات الشخصية بنجاح.')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(e.toString().replaceFirst('Exception: ', ''))),
          );
        }
      }
    }
    nameCtrl.dispose();
    phoneCtrl.dispose();
    emailCtrl.dispose();
    cityCtrl.dispose();
    areaCtrl.dispose();
    passCtrl.dispose();
  }

  Future<void> _openEditVehicle() async {
    final p = _profile;
    if (p == null) return;
    var vehicleType = p.vehicleType ?? 'motorcycle';
    var payoutMethod = p.payoutMethod ?? 'bank_transfer';
    final numberCtrl = TextEditingController(text: p.vehicleNumber ?? '');
    final makeCtrl = TextEditingController(text: p.vehicleMake ?? '');
    final modelCtrl = TextEditingController(text: p.vehicleModel ?? '');
    final yearCtrl = TextEditingController(
        text: p.vehicleYear != null ? '${p.vehicleYear}' : '');
    final colorCtrl = TextEditingController(text: p.vehicleColor ?? '');
    final payoutAccCtrl = TextEditingController();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            MediaQuery.viewInsetsOf(ctx).bottom + AppSpacing.lg,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('بيانات المركبة واستلام الأرباح',
                    style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String>(
                  value: vehicleType,
                  decoration: const InputDecoration(labelText: 'نوع المركبة'),
                  items: const [
                    DropdownMenuItem(
                        value: 'motorcycle', child: Text('دراجة نارية')),
                    DropdownMenuItem(value: 'car', child: Text('سيارة')),
                    DropdownMenuItem(value: 'van', child: Text('فان')),
                    DropdownMenuItem(
                        value: 'bicycle', child: Text('دراجة هوائية')),
                    DropdownMenuItem(
                        value: 'truck', child: Text('شاحنة صغيرة')),
                  ],
                  onChanged: (v) =>
                      setSheet(() => vehicleType = v ?? vehicleType),
                ),
                const SizedBox(height: AppSpacing.sm),
                AurexLabeledField(label: 'رقم اللوحة', controller: numberCtrl),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                        child: AurexLabeledField(
                            label: 'الشركة المصنعة', controller: makeCtrl)),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                        child: AurexLabeledField(
                            label: 'الموديل', controller: modelCtrl)),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: AurexLabeledField(
                        label: 'سنة الصنع',
                        controller: yearCtrl,
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                        child: AurexLabeledField(
                            label: 'اللون', controller: colorCtrl)),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<String>(
                  value: payoutMethod,
                  decoration:
                      const InputDecoration(labelText: 'طريقة استلام الأرباح'),
                  items: const [
                    DropdownMenuItem(
                        value: 'bank_transfer', child: Text('تحويل بنكي')),
                    DropdownMenuItem(
                        value: 'wallet', child: Text('محفظة إلكترونية')),
                    DropdownMenuItem(
                        value: 'cash_pickup', child: Text('استلام نقدي')),
                  ],
                  onChanged: (v) =>
                      setSheet(() => payoutMethod = v ?? payoutMethod),
                ),
                const SizedBox(height: AppSpacing.sm),
                AurexLabeledField(
                  label: 'رقم الحساب / المحفظة (اختياري للتحديث)',
                  controller: payoutAccCtrl,
                  hint: p.payoutAccountMasked ?? 'أدخل رقم الحساب أو المحفظة',
                ),
                const SizedBox(height: AppSpacing.md),
                ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('حفظ بيانات المركبة'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved == true && mounted) {
      try {
        await widget.service.updateVehicle(
          vehicleType: vehicleType,
          vehicleNumber: numberCtrl.text,
          vehicleMake: makeCtrl.text,
          vehicleModel: modelCtrl.text,
          vehicleYear: int.tryParse(yearCtrl.text.trim()),
          vehicleColor: colorCtrl.text,
          payoutMethod: payoutMethod,
          payoutAccount: payoutAccCtrl.text,
        );
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('تم حفظ بيانات المركبة وطريقة الصرف بنجاح.')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(e.toString().replaceFirst('Exception: ', ''))),
          );
        }
      }
    }
    numberCtrl.dispose();
    makeCtrl.dispose();
    modelCtrl.dispose();
    yearCtrl.dispose();
    colorCtrl.dispose();
    payoutAccCtrl.dispose();
  }

  Future<void> _push(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeTokens.of(context);
    final p = _profile;

    return Scaffold(
      appBar: AppBar(
        title: const Text('حسابي'),
        actions: [
          IconButton(
            tooltip: 'الإعدادات',
            onPressed: () => _push(
              DeliverySettingsScreen(
                  service: widget.service, onLoggedOut: widget.onLoggedOut),
            ),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const AppLoadingState(message: 'جارٍ تحميل الملف الشخصي...')
            : _error != null && p == null
                ? AppErrorState(message: _error!, onRetry: _load)
                : RefreshIndicator(
                    onRefresh: _load,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: ResponsiveContent(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Driver Header Card
                            Container(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topRight,
                                  end: Alignment.bottomLeft,
                                  colors: [tokens.heroStart, tokens.heroEnd],
                                ),
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 30,
                                    backgroundColor: AppColors.softLilac,
                                    child: Text(
                                      p!.name.isNotEmpty
                                          ? p.name.characters.first
                                          : 'م',
                                      style: const TextStyle(
                                        color: AppColors.matteCharcoal,
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p.name,
                                          style: const TextStyle(
                                            color: AppColors.pureWhite,
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          '${p.phone} • ${p.email}',
                                          style: TextStyle(
                                            color: AppColors.pureWhite
                                                .withOpacity(0.78),
                                            fontSize: 12.5,
                                          ),
                                        ),
                                        if (p.applicationNumber != null)
                                          Text(
                                            'رقم المندوب: ${p.applicationNumber}',
                                            style: const TextStyle(
                                                color: AppColors.mintGreen,
                                                fontSize: 12),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),

                            // Personal & Vehicle Summary
                            AurexSectionCard(
                              title: 'بيانات المندوب والمركبة',
                              child: Column(
                                children: [
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(
                                        Icons.location_city_outlined),
                                    title: const Text('نطاق التشغيل'),
                                    subtitle: Text(
                                        '${p.city ?? 'غير محدد'}${p.area != null ? ' - ${p.area}' : ''}'),
                                    trailing: TextButton(
                                        onPressed: _openEditProfile,
                                        child: const Text('تعديل')),
                                  ),
                                  const Divider(),
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(
                                        Icons.directions_bike_outlined),
                                    title: const Text('المركبة وطريقة الصرف'),
                                    subtitle: Text(
                                      '${p.vehicleType ?? '—'} • لوحة ${p.vehicleNumber ?? '—'}'
                                      '${p.vehicleModel != null ? ' • ${p.vehicleModel}' : ''}'
                                      '${p.payoutAccountMasked != null ? '\nحساب الصرف: ${p.payoutAccountMasked}' : ''}',
                                    ),
                                    trailing: TextButton(
                                        onPressed: _openEditVehicle,
                                        child: const Text('تعديل')),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),

                            // Operations & Compliance Links
                            AurexSectionCard(
                              title: 'الامتثال والخدمات المساندة',
                              child: Column(
                                children: [
                                  _NavTile(
                                    icon: Icons.badge_outlined,
                                    title: 'مركز الوثائق',
                                    subtitle:
                                        'الهوية، الرخصة، الاستمارة والتأمين',
                                    onTap: () => _push(DeliveryDocumentsScreen(
                                        service: widget.service)),
                                  ),
                                  _NavTile(
                                    icon: Icons.schedule_rounded,
                                    title: 'المناوبات وسجل الورديات',
                                    onTap: () => _push(DeliveryShiftsScreen(
                                        service: widget.service)),
                                  ),
                                  _NavTile(
                                    icon: Icons.insights_rounded,
                                    title: 'الأداء وتقييمات العملاء',
                                    onTap: () => _push(
                                        DeliveryPerformanceScreen(
                                            service: widget.service)),
                                  ),
                                  _NavTile(
                                    icon: Icons.emoji_events_outlined,
                                    title: 'المكافآت والتحديات',
                                    onTap: () => _push(DeliveryRewardsScreen(
                                        service: widget.service)),
                                  ),
                                  _NavTile(
                                    icon: Icons.support_agent_rounded,
                                    title: 'الدعم والشكاوى',
                                    onTap: () => _push(
                                        DeliverySupportCenterScreen(
                                            service: widget.service)),
                                  ),
                                  _NavTile(
                                    icon: Icons.health_and_safety_outlined,
                                    title: 'مركز السلامة والطوارئ',
                                    onTap: () => _push(
                                        DeliverySafetyCenterScreen(
                                            service: widget.service)),
                                  ),
                                  _NavTile(
                                    icon: Icons.settings_outlined,
                                    title: 'إعدادات التطبيق والأمان',
                                    onTap: () => _push(
                                      DeliverySettingsScreen(
                                        service: widget.service,
                                        onLoggedOut: widget.onLoggedOut,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            OutlinedButton.icon(
                              onPressed: () async {
                                await widget.service.logout();
                                widget.onLoggedOut();
                              },
                              icon: Icon(Icons.logout_rounded,
                                  color: tokens.danger),
                              label: Text('تسجيل الخروج',
                                  style: TextStyle(color: tokens.danger)),
                            ),
                            const SizedBox(height: AppSpacing.xl),
                          ],
                        ),
                      ),
                    ),
                  ),
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(title),
      subtitle: subtitle != null ? Text(subtitle!) : null,
      trailing: const Icon(Icons.chevron_left_rounded),
      onTap: onTap,
    );
  }
}
