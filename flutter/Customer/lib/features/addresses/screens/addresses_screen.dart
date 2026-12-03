import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../controllers/address_controller.dart';
import '../models/customer_address_model.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/widgets/app_async_state.dart';

class AddressesScreen extends StatefulWidget {
  const AddressesScreen({super.key, this.controller});
  final AddressController? controller;
  @override
  State<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends State<AddressesScreen> {
  late final AddressController _controller;
  late final bool _ownsController;
  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? AddressController();
    _ownsController = widget.controller == null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.load());
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
        textDirection: Directionality.of(context),
        child: AnimatedBuilder(
            animation: _controller,
            builder: (_, __) => Scaffold(
                appBar: AppBar(title: Text(AppLocalizations.translate("عناويني"))),
                floatingActionButton: FloatingActionButton.extended(
                    backgroundColor: Color(AppColors.orange),
                    onPressed: _edit,
                    icon: Icon(Icons.add),
                    label: Text(AppLocalizations.translate("إضافة عنوان"))),
                body: _body())));
  }

  Widget _body() {
    if (_controller.isLoading && _controller.addresses.isEmpty)
      return AppLoadingState(message: AppLocalizations.translate('جارٍ تحميل العناوين...'));
    if (_controller.status == AddressStatus.error && _controller.addresses.isEmpty)
      return AppErrorState(
          message: _controller.errorMessage ?? AppLocalizations.translate('تعذر تحميل العناوين.'),
          onRetry: _controller.load);
    if (_controller.addresses.isEmpty)
      return AppEmptyState(
          message: AppLocalizations.translate('لم تضف أي عنوان بعد.'), icon: Icons.location_off_outlined);
    return ListView.builder(
        padding: EdgeInsets.fromLTRB(14, 14, 14, 100),
        itemCount: _controller.addresses.length,
        itemBuilder: (_, index) {
          final item = _controller.addresses[index];
          return Card(
              margin: EdgeInsets.only(bottom: 10),
              child: ListTile(
                  onTap: () => _controller.setDefault(item.id),
                  title: Row(children: [
                    Expanded(child: Text(item.label, style: TextStyle(fontWeight: FontWeight.w800))),
                    if (item.isDefault)
                      Chip(label: Text(AppLocalizations.translate("افتراضي")), backgroundColor: Color(0xFFFFE8C2))
                  ]),
                  subtitle: Padding(padding: EdgeInsets.only(top: 5), child: Text(item.summary)),
                  leading: Icon(item.isDefault ? Icons.location_on : Icons.location_on_outlined,
                      color: item.isDefault ? Color(AppColors.orange) : Color(AppColors.darkBlue)),
                  trailing: PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'edit') _edit(item);
                        if (value == 'delete') _delete(item);
                      },
                      itemBuilder: (_) => [
                            PopupMenuItem(value: 'edit', child: Text(AppLocalizations.translate("تعديل"))),
                            PopupMenuItem(value: 'delete', child: Text(AppLocalizations.translate("حذف")))
                          ])));
        });
  }

  Future<void> _edit([CustomerAddressModel? item]) async {
    final data =
        await showDialog<Map<String, dynamic>>(context: context, builder: (_) => _AddressDialog(initial: item));
    if (data != null) await _controller.save(data, id: item?.id);
  }

  Future<void> _delete(CustomerAddressModel item) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
                title: Text(AppLocalizations.translate("حذف العنوان")),
                content: Text(AppLocalizations.translate("هل تريد حذف هذا العنوان؟")),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false), child: Text(AppLocalizations.translate("إلغاء"))),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true), child: Text(AppLocalizations.translate("حذف")))
                ]));
    if (ok == true) await _controller.remove(item.id);
  }
}

class _AddressDialog extends StatefulWidget {
  const _AddressDialog({this.initial});
  final CustomerAddressModel? initial;
  @override
  State<_AddressDialog> createState() => _AddressDialogState();
}

class _AddressDialogState extends State<_AddressDialog> {
  final _formKey = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _fields = {
    'label': TextEditingController(text: widget.initial?.label ?? ''),
    'governorate': TextEditingController(text: widget.initial?.governorate ?? ''),
    'city': TextEditingController(text: widget.initial?.city ?? ''),
    'district': TextEditingController(text: widget.initial?.district ?? ''),
    'street': TextEditingController(text: widget.initial?.street ?? ''),
    'details': TextEditingController(text: widget.initial?.details ?? ''),
  };
  @override
  void dispose() {
    for (final item in _fields.values) {
      item.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: Directionality.of(context),
      child: AlertDialog(
        title: Text(widget.initial == null ? 'إضافة عنوان' : 'تعديل العنوان'),
        content: SizedBox(
          width: 420,
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(child: Column(children: _fields.entries.map(_field).toList())),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(AppLocalizations.translate("إلغاء"))),
          FilledButton(onPressed: _save, child: Text(AppLocalizations.translate("حفظ"))),
        ],
      ),
    );
  }

  Widget _field(MapEntry<String, TextEditingController> entry) {
    return Padding(
      padding: EdgeInsets.only(bottom: 9),
      child: TextFormField(
        controller: entry.value,
        decoration: InputDecoration(labelText: _label(entry.key), border: OutlineInputBorder()),
        validator: (value) {
          if (entry.key == 'details' || (value?.trim().isNotEmpty ?? false)) return null;
          return 'هذا الحقل مطلوب';
        },
      ),
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, {
      for (final entry in _fields.entries) entry.key: entry.value.text.trim(),
      'is_default': widget.initial?.isDefault ?? false
    });
  }
}

String _label(String key) =>
    {
      'label': 'اسم العنوان',
      'governorate': 'المحافظة',
      'city': 'المدينة',
      'district': 'الحي',
      'street': 'الشارع',
      'details': 'تفاصيل إضافية'
    }[key] ??
    key;
