import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import 'product_repository.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key, required this.databaseProvider});

  final ProductDatabaseProvider databaseProvider;

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  late final ProductRepository _repository;
  final TextEditingController _searchController = TextEditingController();
  List<ProductRecord> _products = [];
  bool _loading = true;
  bool? _activeOnly = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repository = ProductRepository(widget.databaseProvider);
    _loadProducts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _repository.getProducts(
        search: _searchController.text,
        activeOnly: _activeOnly,
      );
      if (!mounted) return;
      setState(() {
        _products = result;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'تعذر تحميل الأصناف: $error';
        _loading = false;
      });
    }
  }

  Future<void> _openEditor([ProductRecord? product]) async {
    try {
      final options = await _repository.getFormOptions();
      if (!mounted) return;

      final result = await showDialog<ProductRecord>(
        context: context,
        barrierDismissible: false,
        builder: (_) =>
            _ProductEditorDialog(product: product, options: options),
      );
      if (result == null || !mounted) return;

      await _repository.save(result);
      await _loadProducts();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              product == null ? 'تمت إضافة الصنف بنجاح' : 'تم حفظ تعديل الصنف',
              textAlign: TextAlign.center,
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('تعذر حفظ الصنف: $error'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  Future<void> _changeStatus(ProductRecord product, bool active) async {
    try {
      await _repository.setActive(product.id!, active);
      await _loadProducts();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('تعذر تغيير حالة الصنف: $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('دليل الأصناف'),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          actions: [
            IconButton(
              tooltip: 'تحديث',
              onPressed: _loadProducts,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _openEditor(),
          backgroundColor: AppColors.accent,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add),
          label: const Text('إضافة صنف'),
        ),
        body: Column(
          children: [
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
              child: Column(
                children: [
                  TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onChanged: (_) => _loadProducts(),
                    decoration: InputDecoration(
                      hintText: 'ابحث باسم الصنف أو الباركود...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        tooltip: 'مسح البحث',
                        onPressed: () {
                          _searchController.clear();
                          _loadProducts();
                        },
                        icon: const Icon(Icons.close),
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF4F6F9),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _filterChip('النشطة', true),
                      const SizedBox(width: 7),
                      _filterChip('غير النشطة', false),
                      const SizedBox(width: 7),
                      _filterChip('الكل', null),
                      const Spacer(),
                      Text(
                        '${_products.length} صنف',
                        style: const TextStyle(
                          color: Colors.blueGrey,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String label, bool? value) {
    final selected = _activeOnly == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        setState(() => _activeOnly = value);
        _loadProducts();
      },
      selectedColor: AppColors.primary.withValues(alpha: 0.13),
      labelStyle: TextStyle(
        color: selected ? AppColors.primary : Colors.blueGrey,
        fontSize: 12,
        fontWeight: selected ? FontWeight.bold : FontWeight.normal,
      ),
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 3),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 34),
              const SizedBox(height: 8),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _loadProducts,
                icon: const Icon(Icons.refresh),
                label: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      );
    }
    if (_products.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.inventory_2_outlined,
              size: 54,
              color: Colors.blueGrey.shade300,
            ),
            const SizedBox(height: 10),
            const Text('لا توجد أصناف مطابقة'),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _openEditor(),
              icon: const Icon(Icons.add),
              label: const Text('إضافة أول صنف'),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadProducts,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 88),
        itemCount: _products.length,
        separatorBuilder: (_, _) => const SizedBox(height: 7),
        itemBuilder: (context, index) {
          final product = _products[index];
          return Card(
            margin: EdgeInsets.zero,
            elevation: 1,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: const BorderSide(color: Color(0xFFE3E8EF)),
            ),
            child: ListTile(
              onTap: () => _openEditor(product),
              leading: CircleAvatar(
                backgroundColor: AppColors.primary.withValues(alpha: 0.10),
                child: Icon(
                  Icons.inventory_2_outlined,
                  color: AppColors.primary,
                ),
              ),
              title: Text(
                product.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  [
                    if (product.barcode.isNotEmpty)
                      'الباركود: ${product.barcode}',
                    'المتوفر: ${_formatNumber(product.currentStock)} ${product.unit}',
                  ].join('  •  '),
                  maxLines: 2,
                  style: const TextStyle(fontSize: 11, color: Colors.blueGrey),
                ),
              ),
              trailing: SizedBox(
                width: 92,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Flexible(
                      child: Text(
                        '${_formatNumber(product.salePrice)} ${product.currencyCode}',
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    PopupMenuButton<String>(
                      padding: EdgeInsets.zero,
                      onSelected: (value) =>
                          _changeStatus(product, value == 'activate'),
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: product.isActive ? 'deactivate' : 'activate',
                          child: Text(
                            product.isActive ? 'إيقاف الصنف' : 'تفعيل الصنف',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  String _formatNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.toStringAsFixed(0);
    }
    return value.toStringAsFixed(2);
  }
}

class _ProductEditorDialog extends StatefulWidget {
  const _ProductEditorDialog({required this.options, this.product});

  final ProductFormOptions options;
  final ProductRecord? product;

  @override
  State<_ProductEditorDialog> createState() => _ProductEditorDialogState();
}

class _ProductEditorDialogState extends State<_ProductEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _code;
  late final TextEditingController _barcode;
  late final TextEditingController _name;
  late final TextEditingController _unit;
  late final TextEditingController _purchasePrice;
  late final TextEditingController _salePrice;
  late final TextEditingController _openingQuantity;
  late final TextEditingController _unit2;
  late final TextEditingController _unit2Factor;
  late final TextEditingController _unit2Price;
  late final TextEditingController _unit3;
  late final TextEditingController _unit3Factor;
  late final TextEditingController _unit3Price;

  late int? _cashboxId;
  late int? _storeId;
  late int _defaultUnit;
  late bool _expiryEnabled;
  late DateTime? _expiryDate;
  bool _saving = false;

  ProductRecord? get _product => widget.product;

  @override
  void initState() {
    super.initState();
    final p = _product;
    _code = TextEditingController(text: p?.code ?? '');
    _barcode = TextEditingController(text: p?.barcode ?? '');
    _name = TextEditingController(text: p?.name ?? '');
    _unit = TextEditingController(text: p?.unit ?? 'حبة');
    _purchasePrice = TextEditingController(
      text: _numberText(p?.purchasePrice ?? 0),
    );
    _salePrice = TextEditingController(text: _numberText(p?.salePrice ?? 0));
    _openingQuantity = TextEditingController(
      text: _numberText(p?.openingQuantity ?? 0),
    );
    _unit2 = TextEditingController(text: p?.unit2 ?? '');
    _unit2Factor = TextEditingController(
      text: _numberText(p?.unit2Factor ?? 0),
    );
    _unit2Price = TextEditingController(
      text: _numberText(p?.unit2SalePrice ?? 0),
    );
    _unit3 = TextEditingController(text: p?.unit3 ?? '');
    _unit3Factor = TextEditingController(
      text: _numberText(p?.unit3Factor ?? 0),
    );
    _unit3Price = TextEditingController(
      text: _numberText(p?.unit3SalePrice ?? 0),
    );
    _cashboxId = p?.defaultCashboxId;
    _storeId = p?.defaultStoreId ?? widget.options.defaultStoreId;
    _defaultUnit = p?.defaultUnit ?? 1;
    _expiryEnabled = p?.expiryEnabled ?? false;
    _expiryDate = p == null || p.expiryDate.isEmpty
        ? null
        : DateTime.tryParse(p.expiryDate);
  }

  @override
  void dispose() {
    _code.dispose();
    _barcode.dispose();
    _name.dispose();
    _unit.dispose();
    _purchasePrice.dispose();
    _salePrice.dispose();
    _openingQuantity.dispose();
    _unit2.dispose();
    _unit2Factor.dispose();
    _unit2Price.dispose();
    _unit3.dispose();
    _unit3Factor.dispose();
    _unit3Price.dispose();
    super.dispose();
  }

  String _numberText(double value) => value == 0 ? '' : value.toString();

  double _number(TextEditingController controller) {
    return double.tryParse(controller.text.trim().replaceAll(',', '.')) ?? 0;
  }

  Future<void> _chooseExpiryDate() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _expiryDate ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'تاريخ الانتهاء',
      cancelText: 'إلغاء',
      confirmText: 'اختيار',
    );
    if (!mounted || selected == null) return;
    setState(() => _expiryDate = selected);
  }

  Future<void> _submit() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    if (_expiryEnabled && _expiryDate == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('حدد تاريخ انتهاء الصنف')));
      return;
    }
    if ((_unit2.text.trim().isEmpty && _defaultUnit == 2) ||
        (_unit3.text.trim().isEmpty && _defaultUnit == 3)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الوحدة الافتراضية المحددة غير مكتملة')),
      );
      return;
    }
    if (_unit2.text.trim().isNotEmpty && _number(_unit2Factor) <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أدخل معامل تحويل صحيحاً للوحدة الثانية')),
      );
      return;
    }
    if (_unit3.text.trim().isNotEmpty && _number(_unit3Factor) <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أدخل معامل تحويل صحيحاً للوحدة الثالثة')),
      );
      return;
    }

    setState(() => _saving = true);
    final p = ProductRecord(
      id: _product?.id,
      code: _code.text,
      barcode: _barcode.text,
      name: _name.text,
      unit: _unit.text,
      currencyCode: widget.options.defaultCurrencyCode,
      purchasePrice: _number(_purchasePrice),
      salePrice: _number(_salePrice),
      unit2: _unit2.text,
      unit2Factor: _number(_unit2Factor),
      unit2SalePrice: _number(_unit2Price),
      unit3: _unit3.text,
      unit3Factor: _number(_unit3Factor),
      unit3SalePrice: _number(_unit3Price),
      defaultUnit: _defaultUnit,
      openingQuantity: _number(_openingQuantity),
      expiryEnabled: _expiryEnabled,
      expiryDate: _expiryEnabled ? _expiryDate!.toIso8601String() : '',
      defaultCashboxId: _cashboxId,
      defaultStoreId: _storeId,
      isActive: _product?.isActive ?? true,
    );
    if (!mounted) return;
    Navigator.of(context).pop(p);
  }

  @override
  Widget build(BuildContext context) {
    final stores = widget.options.stores;
    final cashboxes = widget.options.cashboxes;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 620,
            maxHeight: MediaQuery.sizeOf(context).height * 0.92,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _product == null
                            ? 'إضافة صنف جديد'
                            : 'تعديل بيانات الصنف',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close, color: Colors.white),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
              Flexible(
                child: Form(
                  key: _formKey,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _field(
                          controller: _name,
                          label: 'اسم الصنف',
                          required: true,
                          icon: Icons.inventory_2_outlined,
                        ),
                        const SizedBox(height: 9),
                        _twoFields(
                          _field(controller: _code, label: 'رقم الصنف'),
                          _field(controller: _barcode, label: 'الباركود'),
                        ),
                        const SizedBox(height: 9),
                        _twoFields(
                          _field(
                            controller: _unit,
                            label: 'الوحدة الأولى',
                            required: true,
                          ),
                          _readOnlyField(
                            'العملة الافتراضية',
                            widget.options.defaultCurrencyCode,
                          ),
                        ),
                        const SizedBox(height: 9),
                        _twoFields(
                          _numberField(_purchasePrice, 'سعر التكلفة'),
                          _numberField(_salePrice, 'سعر البيع'),
                        ),
                        const SizedBox(height: 9),
                        _twoFields(
                          _numberField(
                            _openingQuantity,
                            _product == null
                                ? 'الكمية الافتتاحية'
                                : 'الكمية الافتتاحية (للقراءة فقط)',
                            enabled: _product == null,
                          ),
                          _dropdownStore(stores),
                        ),
                        const SizedBox(height: 9),
                        _dropdownCashbox(cashboxes),
                        const SizedBox(height: 14),
                        _sectionTitle('الوحدة الثانية - اختياري'),
                        const SizedBox(height: 7),
                        _field(controller: _unit2, label: 'اسم الوحدة الثانية'),
                        const SizedBox(height: 7),
                        _twoFields(
                          _numberField(_unit2Factor, 'عدد الوحدة الثانية'),
                          _numberField(_unit2Price, 'سعر بيع الوحدة الثانية'),
                        ),
                        const SizedBox(height: 14),
                        _sectionTitle('الوحدة الثالثة - اختياري'),
                        const SizedBox(height: 7),
                        _field(controller: _unit3, label: 'اسم الوحدة الثالثة'),
                        const SizedBox(height: 7),
                        _twoFields(
                          _numberField(_unit3Factor, 'عدد الوحدة الثالثة'),
                          _numberField(_unit3Price, 'سعر بيع الوحدة الثالثة'),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<int>(
                          initialValue: _defaultUnit,
                          decoration: const InputDecoration(
                            labelText: 'الوحدة الافتراضية',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 1,
                              child: Text('الوحدة الأولى'),
                            ),
                            DropdownMenuItem(
                              value: 2,
                              child: Text('الوحدة الثانية'),
                            ),
                            DropdownMenuItem(
                              value: 3,
                              child: Text('الوحدة الثالثة'),
                            ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _defaultUnit = value);
                            }
                          },
                        ),
                        const SizedBox(height: 10),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: const Text('تفعيل تاريخ الانتهاء للصنف'),
                          value: _expiryEnabled,
                          onChanged: (value) =>
                              setState(() => _expiryEnabled = value),
                        ),
                        if (_expiryEnabled)
                          OutlinedButton.icon(
                            onPressed: _chooseExpiryDate,
                            icon: const Icon(Icons.calendar_month),
                            label: Text(
                              _expiryDate == null
                                  ? 'تحديد تاريخ الانتهاء'
                                  : 'تاريخ الانتهاء: ${_expiryDate!.year.toString().padLeft(4, '0')}-${_expiryDate!.month.toString().padLeft(2, '0')}-${_expiryDate!.day.toString().padLeft(2, '0')}',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _submit,
                        icon: _saving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: const Text('حفظ'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _saving
                            ? null
                            : () => Navigator.pop(context),
                        child: const Text('إلغاء'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        color: AppColors.primary,
        fontWeight: FontWeight.bold,
        fontSize: 13,
      ),
    );
  }

  Widget _twoFields(Widget first, Widget second) {
    return Row(
      children: [
        Expanded(child: first),
        const SizedBox(width: 8),
        Expanded(child: second),
      ],
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    bool required = false,
    IconData? icon,
  }) {
    return TextFormField(
      controller: controller,
      textInputAction: TextInputAction.next,
      validator: required
          ? (value) =>
                value == null || value.trim().isEmpty ? 'هذا الحقل مطلوب' : null
          : null,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: icon == null ? null : Icon(icon, size: 19),
        border: const OutlineInputBorder(),
        isDense: true,
      ),
    );
  }

  Widget _numberField(
    TextEditingController controller,
    String label, {
    bool enabled = true,
  }) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      validator: (value) {
        final text = (value ?? '').trim();
        if (text.isEmpty) return null;
        final parsed = double.tryParse(text.replaceAll(',', '.'));
        if (parsed == null || parsed < 0) return 'أدخل رقماً صحيحاً';
        return null;
      },
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
    );
  }

  Widget _readOnlyField(String label, String value) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      child: Align(
        alignment: Alignment.centerRight,
        child: Text(value, textDirection: TextDirection.ltr),
      ),
    );
  }

  Widget _dropdownStore(List<ProductLookupOption> stores) {
    return DropdownButtonFormField<int?>(
      initialValue: _storeId,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'مخزن التوريد المخزني',
        border: OutlineInputBorder(),
        isDense: true,
      ),
      items: [
        const DropdownMenuItem<int?>(value: null, child: Text('بدون مخزن')),
        ...stores.map(
          (store) => DropdownMenuItem<int?>(
            value: store.id,
            child: Text(store.name, overflow: TextOverflow.ellipsis),
          ),
        ),
      ],
      onChanged: (value) => setState(() => _storeId = value),
    );
  }

  Widget _dropdownCashbox(List<ProductLookupOption> cashboxes) {
    return DropdownButtonFormField<int?>(
      initialValue: _cashboxId,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'الصندوق النقدي الافتراضي',
        border: OutlineInputBorder(),
        isDense: true,
      ),
      items: [
        const DropdownMenuItem<int?>(value: null, child: Text('بدون صندوق')),
        ...cashboxes.map(
          (cashbox) => DropdownMenuItem<int?>(
            value: cashbox.id,
            child: Text(cashbox.name, overflow: TextOverflow.ellipsis),
          ),
        ),
      ],
      onChanged: (value) => setState(() => _cashboxId = value),
    );
  }
}
