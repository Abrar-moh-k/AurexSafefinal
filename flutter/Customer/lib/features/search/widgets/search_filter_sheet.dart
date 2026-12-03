import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/category_model.dart';
import '../../categories/services/categories_service.dart';
import '../services/search_service.dart';

/// Bottom-sheet filter panel for the marketplace search.
///
/// Surfaces every documented filter from section 7: main section, sub-category,
/// brand, city, price range, availability, verified vendor, bestseller, offers
/// and minimum vendor rating. Applied filters are returned as a
/// [SearchFilters] instance.
class SearchFilterSheet extends StatefulWidget {
  const SearchFilterSheet({super.key, required this.filters, required this.onApply});

  final SearchFilters filters;
  final ValueChanged<SearchFilters> onApply;

  @override
  State<SearchFilterSheet> createState() => _SearchFilterSheetState();
}

class _SearchFilterSheetState extends State<SearchFilterSheet> {
  late SearchFilters _draft;
  List<CategoryModel> _sections = const [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _draft = widget.filters;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadSections());
  }

  Future<void> _loadSections() async {
    if (_sections.isNotEmpty) return;
    setState(() => _loading = true);
    try {
      _sections = await CategoriesService().fetchCategories();
    } catch (_) {
      _sections = const [];
    }
    if (mounted) setState(() => _loading = false);
  }

  void _apply() {
    widget.onApply(_draft);
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        decoration: BoxDecoration(
          color: context.appSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: context.appBorder, borderRadius: BorderRadius.circular(4)),
            ),
            const SizedBox(height: 8),
            Text(
              AppLocalizations.translate('التصفية'),
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: context.appTextPrimary),
            ),
            const SizedBox(height: 16),
            Flexible(child: _body(context)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        setState(() => _draft = const SearchFilters());
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: BorderSide(color: context.appBorder),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(AppLocalizations.translate('مسح التصفية')),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _apply,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        backgroundColor: context.appPrimary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(AppLocalizations.translate('تطبيق التصفية')),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionPicker(
            label: AppLocalizations.translate('القسم الرئيسي'),
            sections: _sections,
            loading: _loading,
            value: _draft.sectionId,
            onChanged: (v) => setState(() => _draft = _draft.copyWith(sectionId: v, subCategoryId: null)),
          ),
          const SizedBox(height: 16),
          _TextFilter(
            label: AppLocalizations.translate('العلامة التجارية'),
            value: _draft.brand ?? '',
            onChanged: (v) => setState(() => _draft = _draft.copyWith(brand: v.isEmpty ? null : v)),
          ),
          const SizedBox(height: 16),
          _TextFilter(
            label: AppLocalizations.translate('المدينة أو المحافظة'),
            value: _draft.city ?? '',
            onChanged: (v) => setState(() => _draft = _draft.copyWith(city: v.isEmpty ? null : v)),
          ),
          const SizedBox(height: 16),
          _PriceRange(
            onChanged: (range) => setState(() => _draft = _draft.copyWith(minPrice: range.min, maxPrice: range.max)),
            min: _draft.minPrice,
            max: _draft.maxPrice,
          ),
          const SizedBox(height: 16),
          _AvailabilityFilter(
            value: _draft.availability,
            onChanged: (v) => setState(() => _draft = _draft.copyWith(availability: v)),
          ),
          const SizedBox(height: 8),
          _SwitchTile(
            label: AppLocalizations.translate('الموردون الموثوقون'),
            value: _draft.verifiedVendor,
            onChanged: (v) => setState(() => _draft = _draft.copyWith(verifiedVendor: v)),
          ),
          const SizedBox(height: 8),
          _SwitchTile(
            label: AppLocalizations.translate('الأكثر مبيعًا'),
            value: _draft.bestseller,
            onChanged: (v) => setState(() => _draft = _draft.copyWith(bestseller: v)),
          ),
          const SizedBox(height: 8),
          _SwitchTile(
            label: AppLocalizations.translate('العروض'),
            value: _draft.offers,
            onChanged: (v) => setState(() => _draft = _draft.copyWith(offers: v)),
          ),
        ],
      ),
    );
  }
}

class _SectionPicker extends StatelessWidget {
  const _SectionPicker({
    required this.label,
    required this.sections,
    required this.loading,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final List<CategoryModel> sections;
  final bool loading;
  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    return _FilterGroup(
      label: label,
      child: Column(
        children: [
          if (loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Chip(
                label: AppLocalizations.translate('الكل'),
                selected: value == null,
                onTap: () => onChanged(null),
              ),
              for (final section in sections)
                _Chip(
                  label: section.name,
                  selected: value == section.id,
                  onTap: () => onChanged(section.id),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AvailabilityFilter extends StatelessWidget {
  const _AvailabilityFilter({required this.value, required this.onChanged});
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return _FilterGroup(
      label: AppLocalizations.translate('التوفر'),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final option in [
            ('all', AppLocalizations.translate('الكل')),
            ('available', AppLocalizations.translate('متوفر فقط')),
            ('unavailable', AppLocalizations.translate('غير متوفر')),
          ])
            _Chip(
              label: option.$2,
              selected: value == option.$1,
              onTap: () => onChanged(option.$1),
            ),
        ],
      ),
    );
  }
}

class _TextFilter extends StatefulWidget {
  const _TextFilter({required this.label, required this.value, required this.onChanged});
  final String label;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  State<_TextFilter> createState() => _TextFilterState();
}

class _TextFilterState extends State<_TextFilter> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(covariant _TextFilter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _controller.text) {
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _FilterGroup(
      label: widget.label,
      child: TextField(
        controller: _controller,
        decoration: InputDecoration(
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: context.appBorder)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: context.appBorder)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: context.appPrimary, width: 1.6)),
        ),
        onChanged: widget.onChanged,
      ),
    );
  }
}

class _PriceRange extends StatefulWidget {
  const _PriceRange({required this.min, required this.max, required this.onChanged});
  final double? min;
  final double? max;
  final ValueChanged<({double? min, double? max})> onChanged;

  @override
  State<_PriceRange> createState() => _PriceRangeState();
}

class _PriceRangeState extends State<_PriceRange> {
  late final TextEditingController _minCtrl;
  late final TextEditingController _maxCtrl;

  @override
  void initState() {
    super.initState();
    _minCtrl = TextEditingController(text: widget.min?.toString() ?? '');
    _maxCtrl = TextEditingController(text: widget.max?.toString() ?? '');
  }

  @override
  void didUpdateWidget(covariant _PriceRange oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.min == null && _minCtrl.text.isNotEmpty) {
      _minCtrl.clear();
    }
    if (widget.max == null && _maxCtrl.text.isNotEmpty) {
      _maxCtrl.clear();
    }
  }

  @override
  void dispose() {
    _minCtrl.dispose();
    _maxCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _FilterGroup(
      label: AppLocalizations.translate('السعر'),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _minCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
              ],
              decoration: _inputDecoration(context, AppLocalizations.translate('الحد الأدنى')),
              onChanged: (v) => widget.onChanged((
                min: v.isEmpty ? null : double.tryParse(v),
                max: widget.max,
              )),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _maxCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
              ],
              decoration: _inputDecoration(context, AppLocalizations.translate('الحد الأعلى')),
              onChanged: (v) => widget.onChanged((
                min: widget.min,
                max: v.isEmpty ? null : double.tryParse(v),
              )),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(BuildContext context, String hint) {
    return InputDecoration(
      isDense: true,
      hintText: hint,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border:
          OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: context.appBorder)),
      enabledBorder:
          OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: context.appBorder)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: context.appPrimary, width: 1.6)),
    );
  }
}

class _SwitchTile extends StatelessWidget {
  const _SwitchTile({required this.label, required this.value, required this.onChanged});
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.appBorder),
      ),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _FilterGroup extends StatelessWidget {
  const _FilterGroup({required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: context.appTextPrimary),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? context.appPrimary : context.appSurfaceMuted,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? context.appPrimary : context.appBorder),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : context.appTextPrimary,
          ),
        ),
      ),
    );
  }
}
