import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/app_async_state.dart';
import '../../core/widgets/vendor_ui_kit.dart';
import '../vendor_onboarding/vendor_onboarding.dart';
import 'withdrawal_intent.dart';

// Screen 17: Wallet, Payouts & Commissions
class VendorWalletScreen extends StatefulWidget {
  const VendorWalletScreen({super.key, this.embedded = false, this.onOpenKybBank, this.apiClient, this.intentStore});

  final bool embedded;
  final VoidCallback? onOpenKybBank;
  final ApiClient? apiClient;
  final WithdrawalIntentStore? intentStore;

  @override
  State<VendorWalletScreen> createState() => _VendorWalletScreenState();
}

class _VendorWalletScreenState extends State<VendorWalletScreen> {
  late final ApiClient _api;
  late final DurableWithdrawalCoordinator _coordinator;
  bool _loading = true;
  bool _requesting = false;
  String? _error;
  String? _scope;
  int? _userId;
  WithdrawalIntent? _pendingIntent;
  Map<String, dynamic> _data = <String, dynamic>{};
  int _ledgerTab = 0;

  @override
  void initState() {
    super.initState();
    _api = widget.apiClient ?? ApiClient();
    _coordinator = DurableWithdrawalCoordinator(
      store: widget.intentStore ?? SecureWithdrawalIntentStore(),
      send: (intent) async {
        final response = await _api.post(AppConstants.vendorWalletWithdrawalsPath, body: {
          'amount': intent.amount,
          'reason': intent.reason,
          'idempotency_key': intent.key,
          'expected_user_id': intent.userId,
        });
        final data = response['data'];
        if (data is! Map) throw const FormatException('استجابة السحب غير مكتملة.');
        return Map<String, dynamic>.from(data);
      },
    );
    _load();
  }

  @override
  void dispose() {
    if (widget.apiClient == null) _api.dispose();
    super.dispose();
  }

  Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
  List<Map<String, dynamic>> _list(dynamic v) =>
      v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final responses = await Future.wait([_api.get(AppConstants.vendorWalletPath), _api.get(AppConstants.vendorProfilePath)]);
      final user = _map(_map(responses[1]['data'])['user']);
      final userId = int.tryParse('${user['id']}');
      if (userId == null || userId <= 0) throw StateError('تعذر التحقق من هوية الحساب.');
      final scope = '${_api.baseUrl}|user:$userId';
      final pending = await _coordinator.pending(scope);
      if (pending != null && pending.userId != userId) throw StateError('مرجع السحب مرتبط بحساب مختلف.');
      if (mounted) {
        setState(() {
          _data = _map(responses[0]['data']);
          _scope = scope;
          _userId = userId;
          _pendingIntent = pending;
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.detailedMessage;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'تعذر التحقق من الحساب أو التخزين الآمن؛ أعد المحاولة أو تواصل مع الدعم.';
          _loading = false;
        });
      }
    }
  }

  Future<void> _requestWithdrawal() async {
    final scope = _scope;
    final userId = _userId;
    if (_requesting || scope == null || userId == null) return;
    setState(() => _requesting = true);
    try {
      Map<String, dynamic> result;
      if (_pendingIntent != null) {
        // Never create a new key while the prior result is uncertain.
        result = await _coordinator.retry(scope, userId: userId);
      } else {
        final values = await showDialog<({String amount, String reason})>(
          context: context,
          builder: (_) => const _WithdrawalDialog(),
        );
        if (!mounted || values == null) return;
        if (!RegExp(r'^\d{1,10}(?:\.\d{1,2})?$').hasMatch(values.amount)) {
          throw const FormatException('أدخل مبلغاً صحيحاً بمنزلتين عشريتين كحد أقصى.');
        }
        final parts = values.amount.split('.');
        final cents = int.parse(parts[0]) * 100 + int.parse((parts.length == 2 ? parts[1] : '').padRight(2, '0'));
        if (cents < 100 || cents > 999999999999) throw const FormatException('المبلغ خارج الحدود المسموحة.');
        result = await _coordinator.begin(scope, userId: userId, amountCents: cents, reason: values.reason);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم التحقق من طلب السحب #${result['id']}؛ راجع حالته في السجل.')));
      }
    } catch (e) {
      if (mounted) {
        final detail = e is ApiException ? e.detailedMessage : e.toString();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('إذا لم تتأكد النتيجة فأعد التحقق من الطلب المحفوظ أو تواصل مع الدعم. $detail'),
          backgroundColor: const Color(AppColors.error),
        ));
      }
    } finally {
      if (mounted) {
        await _load();
        if (mounted) setState(() => _requesting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const AppLoadingState(message: 'جارٍ تحميل المحفظة والتسويات المالية...');
    if (_error != null) return AppErrorState(message: _error!, onRetry: _load);

    final canWithdraw = _data['can_request_withdrawal'] == true;
    final restriction = _data['withdrawal_restriction_reason']?.toString();
    final bank = _map(_data['bank_account']);
    final transactions = _list(_data['transactions']);
    final withdrawals = _list(_data['withdrawals']);
    final commissions = _list(_data['commissions']);

    final body = RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          VendorExecutiveHeader(
            badgeText: 'المحفظة والتسويات البنكية • SAR',
            title: '${_data['available_balance'] ?? 'غير متاح'} ر.س',
            subtitle: 'الرصيد الظاهر بعد حجز الطلبات القائمة؛ السحب يخضع للمراجعة وليس تحويلاً فورياً.',
            trailing: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(AppColors.deepIndigo),
              ),
              onPressed: !_requesting && (canWithdraw || _pendingIntent != null) ? _requestWithdrawal : null,
              icon: const Icon(Icons.account_balance_wallet_rounded, size: 18),
              label: Text(_pendingIntent == null ? 'طلب سحب' : 'إعادة التحقق من طلب السحب'),
            ),
            bottom: bank.isNotEmpty
                ? Row(
                    children: [
                      const Icon(Icons.account_balance_rounded, color: Colors.white70, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${bank['bank_name']} • ${bank['iban_masked'] ?? ''}',
                          style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                      VendorStatusBadge(status: bank['verification_status']?.toString() ?? 'pending'),
                    ],
                  )
                : null,
          ),
          if (_pendingIntent != null) ...[
            const SizedBox(height: 12),
            VendorAlertBanner(
              severity: 'warning',
              title: 'طلب سحب لم تتأكد نتيجته',
              message: 'المبلغ ${_pendingIntent!.amount.toStringAsFixed(2)} ر.س. أعد التحقق بالمرجع المحفوظ فقط، أو تواصل مع الدعم؛ لا تنشئ طلباً جديداً.',
            ),
          ],
          if (!canWithdraw && restriction != null && restriction.isNotEmpty) ...[
            const SizedBox(height: 12),
            VendorAlertBanner(
              severity: 'warning',
              title: 'متطلبات سحب الأرباح',
              message: restriction,
              actionLabel: widget.onOpenKybBank != null ? 'توثيق الحساب البنكي' : null,
              onAction: widget.onOpenKybBank,
            ),
          ],
          const SizedBox(height: 14),
          VendorResponsiveGrid(
            smallMobileColumns: 1,
            mobileColumns: 2,
            tabletColumns: 3,
            desktopColumns: 3,
            children: [
              VendorKpiCard(
                label: 'الرصيد المعلّق (تحت التسوية)',
                value: '${_data['pending_balance'] ?? 0} SAR',
                icon: Icons.hourglass_top_rounded,
                accentColor: const Color(AppColors.warning),
              ),
              VendorKpiCard(
                label: 'إجمالي الأرباح التاريخية',
                value: '${_data['lifetime_earnings'] ?? 0} SAR',
                icon: Icons.trending_up_rounded,
                accentColor: const Color(AppColors.success),
              ),
              VendorKpiCard(
                label: 'إجمالي المبالغ المسحوبة',
                value: '${_data['total_withdrawn'] ?? 0} SAR',
                icon: Icons.account_balance_wallet_outlined,
                accentColor: const Color(AppColors.executiveNavy),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                selected: _ledgerTab == 0,
                onSelected: (_) => setState(() => _ledgerTab = 0),
                label: Text('الحركات المالية (${transactions.length})'),
              ),
              ChoiceChip(
                selected: _ledgerTab == 1,
                onSelected: (_) => setState(() => _ledgerTab = 1),
                label: Text('طلبات السحب (${withdrawals.length})'),
              ),
              ChoiceChip(
                selected: _ledgerTab == 2,
                onSelected: (_) => setState(() => _ledgerTab = 2),
                label: Text('تفصيل العمولات (${commissions.length})'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          VendorSectionCard(
            title: switch (_ledgerTab) {
              0 => 'سجل حركات المحفظة',
              1 => 'سجل طلبات السحب البنكي',
              _ => 'تفصيل عمولات المنصة وصافي المستحقات',
            },
            child: switch (_ledgerTab) {
              0 => transactions.isEmpty
                  ? const Text('لا توجد حركات مالية مسجلة حتى الآن.')
                  : Column(
                      children: [
                        for (final t in transactions)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.swap_vert_circle_outlined, color: Color(AppColors.electricViolet)),
                            title: Text(t['description']?.toString() ?? t['type']?.toString() ?? ''),
                            subtitle: Text(t['created_at']?.toString() ?? ''),
                            trailing: Text(
                              '${t['amount']} ر.س',
                              style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700),
                            ),
                          ),
                      ],
                    ),
              1 => withdrawals.isEmpty
                  ? const Text('لا توجد طلبات سحب سابقة.')
                  : Column(
                      children: [
                        for (final w in withdrawals)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('${w['amount']} ر.س', style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text('${w['reason'] ?? ''} • ${w['created_at'] ?? ''}'),
                            trailing: VendorStatusBadge(status: w['status']?.toString() ?? 'requested'),
                          ),
                      ],
                    ),
              _ => commissions.isEmpty
                  ? const Text('لا توجد قيود عمولات مسجلة بعد.')
                  : Column(
                      children: [
                        for (final c in commissions)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('طلب #${c['order_id']} • إجمالي: ${c['gross_amount']} ر.س'),
                            subtitle: Text('عمولة المنصة (${c['commission_rate']}%): ${c['platform_amount']} ر.س'),
                            trailing: Text(
                              'صافي: ${c['vendor_amount']} ر.س',
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w700,
                                color: Color(AppColors.success),
                              ),
                            ),
                          ),
                      ],
                    ),
            },
          ),
        ],
      ),
    );

    return widget.embedded
        ? body
        : Scaffold(appBar: AppBar(title: const Text('المحفظة والتسويات المالية')), body: body);
  }
}

/// Owns its controllers until the dialog route finishes its exit animation.
class _WithdrawalDialog extends StatefulWidget {
  const _WithdrawalDialog();
  @override
  State<_WithdrawalDialog> createState() => _WithdrawalDialogState();
}

class _WithdrawalDialogState extends State<_WithdrawalDialog> {
  final _amount = TextEditingController();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('طلب سحب أرباح'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'المبلغ المطلوب سحبه (ر.س) *'),
              ),
              const SizedBox(height: 10),
              TextField(controller: _reason, maxLength: 500, decoration: const InputDecoration(labelText: 'البيان (اختياري)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, (amount: _amount.text.trim(), reason: _reason.text.trim())),
            child: const Text('تأكيد طلب السحب'),
          ),
        ],
      );
}

// Screen 21: Storefront Profile, Operational Policies, KYB Vault & Security
class VendorAccountScreen extends StatefulWidget {
  const VendorAccountScreen({super.key, this.onLogout, this.embedded = false});

  final Future<void> Function()? onLogout;
  final bool embedded;

  @override
  State<VendorAccountScreen> createState() => _VendorAccountScreenState();
}

class _VendorAccountScreenState extends State<VendorAccountScreen> {
  final ApiClient _api = ApiClient();
  bool _loading = true;
  bool _saving = false;
  int _tab = 0;

  final _storeNameCtrl = TextEditingController();
  final _storeDescCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _whatsappCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _warehouseCtrl = TextEditingController();
  final _prepHoursCtrl = TextEditingController();
  final _returnPolicyCtrl = TextEditingController();
  final _warrantyPolicyCtrl = TextEditingController();

  final _currentPassCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();

  String? _logoUrl;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [
      _storeNameCtrl,
      _storeDescCtrl,
      _emailCtrl,
      _phoneCtrl,
      _whatsappCtrl,
      _cityCtrl,
      _warehouseCtrl,
      _prepHoursCtrl,
      _returnPolicyCtrl,
      _warrantyPolicyCtrl,
      _currentPassCtrl,
      _newPassCtrl,
      _confirmPassCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _api.get(AppConstants.vendorStoreSettingsPath);
      final data = _map(res['data']);
      final store = _map(data['store']);
      final policies = _map(data['policies']);

      _storeNameCtrl.text = store['store_name']?.toString() ?? '';
      _storeDescCtrl.text = store['store_description']?.toString() ?? '';
      _emailCtrl.text = store['support_email']?.toString() ?? '';
      _phoneCtrl.text = store['support_phone']?.toString() ?? '';
      _whatsappCtrl.text = store['whatsapp_phone']?.toString() ?? '';
      _cityCtrl.text = store['city']?.toString() ?? '';
      _logoUrl = store['logo_url']?.toString();

      _warehouseCtrl.text = policies['warehouse_address']?.toString() ?? '';
      _prepHoursCtrl.text = (policies['order_preparation_hours'] ?? 24).toString();
      _returnPolicyCtrl.text = policies['return_policy_ar']?.toString() ?? '';
      _warrantyPolicyCtrl.text = policies['warranty_policy_ar']?.toString() ?? '';
    } catch (_) {
      // Fallback to /vendor/profile if store-settings is unavailable
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveSettings() async {
    setState(() => _saving = true);
    try {
      await _api.put(
        AppConstants.vendorStoreSettingsPath,
        body: {
          'store_name': _storeNameCtrl.text.trim(),
          'store_description': _storeDescCtrl.text.trim(),
          if (_logoUrl != null) 'logo_url': _logoUrl,
          'support_email': _emailCtrl.text.trim(),
          'support_phone': _phoneCtrl.text.trim(),
          'whatsapp_phone': _whatsappCtrl.text.trim(),
          'city': _cityCtrl.text.trim(),
          'warehouse_address': _warehouseCtrl.text.trim(),
          'order_preparation_hours': int.tryParse(_prepHoursCtrl.text) ?? 24,
          'return_policy_ar': _returnPolicyCtrl.text.trim(),
          'warranty_policy_ar': _warrantyPolicyCtrl.text.trim(),
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تحديث بيانات وإعدادات المتجر بنجاح.')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.detailedMessage), backgroundColor: const Color(AppColors.error)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changePassword() async {
    setState(() => _saving = true);
    try {
      await _api.put(
        AppConstants.vendorChangePasswordPath,
        body: {
          'current_password': _currentPassCtrl.text,
          'password': _newPassCtrl.text,
          'password_confirmation': _confirmPassCtrl.text,
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تغيير كلمة المرور بنجاح. يرجى تسجيل الدخول مجددًا.')),
        );
      }
      await widget.onLogout?.call();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.detailedMessage), backgroundColor: const Color(AppColors.error)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const AppLoadingState(message: 'جارٍ تحميل إعدادات المتجر والملف التجاري...');

    final content = Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                ChoiceChip(
                  selected: _tab == 0,
                  onSelected: (_) => setState(() => _tab = 0),
                  label: const Text('الهوية والسياسات'),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  selected: _tab == 1,
                  onSelected: (_) => setState(() => _tab = 1),
                  label: const Text('خزنة التوثيق والبنك (KYB)'),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  selected: _tab == 2,
                  onSelected: (_) => setState(() => _tab = 2),
                  label: const Text('الأمان وكلمة المرور'),
                ),
              ],
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _tab == 1
              ? const VendorOnboardingHubScreen(embedded: true)
              : _tab == 2
                  ? _buildSecurityTab()
                  : _buildStoreSettingsTab(),
        ),
      ],
    );

    return widget.embedded ? content : Scaffold(appBar: AppBar(title: const Text('إعدادات المتجر والحساب')), body: content);
  }

  Widget _buildStoreSettingsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        VendorSectionCard(
          title: 'الهوية التجارية للمتجر والسياسات التشغيلية',
          trailing: OutlinedButton.icon(
            onPressed: () async {
              final res = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
              if (res == null || res.files.isEmpty) return;
              final f = res.files.first;
              final up = await _api.postMultipart(
                AppConstants.vendorUploadsPath,
                filePath: f.path,
                bytes: f.bytes,
                fileName: f.name,
              );
              setState(() => _logoUrl = _map(up['data'])['url']?.toString());
            },
            icon: const Icon(Icons.image_outlined, size: 17),
            label: const Text('تحديث الشعار'),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(controller: _storeNameCtrl, decoration: const InputDecoration(labelText: 'اسم المتجر التجاري')),
              const SizedBox(height: 12),
              TextField(
                controller: _storeDescCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'وصف المتجر'),
              ),
              const SizedBox(height: 12),
              VendorResponsiveGrid(
                mobileColumns: 1,
                tabletColumns: 2,
                desktopColumns: 2,
                children: [
                  TextField(controller: _emailCtrl, decoration: const InputDecoration(labelText: 'بريد خدمة العملاء')),
                  TextField(controller: _phoneCtrl, decoration: const InputDecoration(labelText: 'هاتف الدعم')),
                  TextField(controller: _whatsappCtrl, decoration: const InputDecoration(labelText: 'واتساب الأعمال')),
                  TextField(controller: _cityCtrl, decoration: const InputDecoration(labelText: 'المدينة الرئيسية')),
                  TextField(
                    controller: _prepHoursCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'مهلة تجهيز الطلب (ساعات)'),
                  ),
                  TextField(controller: _warehouseCtrl, decoration: const InputDecoration(labelText: 'عنوان المستودع')),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _returnPolicyCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'سياسة الاسترجاع والاستبدال'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _warrantyPolicyCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'سياسة الضمان'),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _saving ? null : _saveSettings,
                child: Text(_saving ? 'جارٍ الحفظ...' : 'حفظ إعدادات المتجر والسياسات'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSecurityTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        VendorSectionCard(
          title: 'تغيير كلمة المرور وتأمين الجلسات',
          subtitle: 'عند تحديث كلمة المرور يتم إلغاء كافة الجلسات المفتوحة على الأجهزة الأخرى تلقائيًا.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _currentPassCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'كلمة المرور الحالية'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _newPassCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'كلمة المرور الجديدة (8 أحرف فأكثر)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _confirmPassCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'تأكيد كلمة المرور الجديدة'),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _saving ? null : _changePassword,
                child: const Text('تحديث كلمة المرور'),
              ),
              if (widget.onLogout != null) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: widget.onLogout,
                  icon: const Icon(Icons.logout_rounded, color: Color(AppColors.error)),
                  label: const Text('تسجيل الخروج من الحساب', style: TextStyle(color: Color(AppColors.error))),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
