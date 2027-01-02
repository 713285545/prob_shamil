import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../inventory/product_repository.dart';
import '../inventory/products_screen.dart';
import 'invoice_repository.dart';

class InvoiceCreationScreen extends StatefulWidget {
  const InvoiceCreationScreen({super.key, required this.databaseProvider});

  final ProductDatabaseProvider databaseProvider;

  @override
  State<InvoiceCreationScreen> createState() => _InvoiceCreationScreenState();
}

class _InvoiceCreationScreenState extends State<InvoiceCreationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  final _discountController = TextEditingController(text: '0');
  final _paidController = TextEditingController(text: '0');

  late final InvoiceRepository _invoiceRepository;
  late final ProductRepository _productRepository;
  late final Future<InvoiceFormOptions> _optionsFuture;

  final List<InvoiceLineDraft> _items = [];

  String _invoiceType = 'sale';
  String _paymentType = 'cash';
  String _invoiceMode = 'items';
  String _currencyCode = 'SAR';

  DateTime _invoiceDate = DateTime.now();

  int? _accountId;
  int? _cashboxId;
  int? _storeId;

  double _taxPercent = 15;
  bool _taxEnabled = false;
  bool _discountEnabled = false;
  bool _taxAfterDiscount = false;
  bool _multiCurrencyEnabled = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _invoiceRepository = InvoiceRepository(widget.databaseProvider);
    _productRepository = ProductRepository(widget.databaseProvider);
    _optionsFuture = _loadOptions();
  }

  Future<InvoiceFormOptions> _loadOptions() async {
    final options = await _invoiceRepository.getFormOptions();

    _currencyCode = options.currencyCode;
    _taxPercent = options.taxPercent;
    _taxEnabled = options.taxEnabled;
    _discountEnabled = options.discountEnabled;
    _taxAfterDiscount = options.taxAfterDiscount;
    _multiCurrencyEnabled = options.multiCurrencyEnabled;
    _storeId = options.defaultStoreId;

    return options;
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _discountController.dispose();
    _paidController.dispose();
    super.dispose();
  }

  double get _subtotal => _items.fold(0, (sum, item) => sum + item.subtotal);

  double get _itemDiscount =>
      _items.fold(0, (sum, item) => sum + item.discountAmount);

  double get _baseAfterItemDiscount =>
      math.max(0, _subtotal - _itemDiscount).toDouble();

  double get _headerDiscount {
    if (!_discountEnabled) return 0;
    final value =
        double.tryParse(_discountController.text.trim().replaceAll(',', '.')) ??
        0;
    return value.clamp(0, _baseAfterItemDiscount).toDouble();
  }

  double get _taxBase {
    if (_taxAfterDiscount) {
      return math.max(0, _baseAfterItemDiscount - _headerDiscount).toDouble();
    }
    return _baseAfterItemDiscount;
  }

  double get _taxAmount => _taxEnabled ? _taxBase * _taxPercent / 100 : 0;

  double get _total => math
      .max(0, _baseAfterItemDiscount - _headerDiscount + _taxAmount)
      .toDouble();

  double _number(String value) {
    return double.tryParse(value.trim().replaceAll(',', '.')) ?? 0;
  }

  String _money(double value) {
    return '${value.toStringAsFixed(2)} $_currencyCode';
  }

  Future<void> _chooseDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _invoiceDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Directionality(textDirection: TextDirection.rtl, child: child!);
      },
    );

    if (selected != null && mounted) {
      setState(() => _invoiceDate = selected);
    }
  }

  Future<void> _openProductCatalog() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            ProductsScreen(databaseProvider: widget.databaseProvider),
      ),
    );
  }

  Future<void> _openProductPicker() async {
    try {
      final products = await _productRepository.getProducts(activeOnly: true);

      if (!mounted) return;

      if (products.isEmpty) {
        _message('لا توجد أصناف نشطة. أضف صنفًا أولًا.');
        return;
      }

      var search = '';
      final selected = await showDialog<ProductRecord>(
        context: context,
        builder: (dialogContext) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: StatefulBuilder(
              builder: (context, setDialogState) {
                return AlertDialog(
                  title: const Text('اختيار الصنف'),
                  content: SizedBox(
                    width: 520,
                    height: 440,
                    child: Column(
                      children: [
                        TextField(
                          autofocus: true,
                          decoration: const InputDecoration(
                            hintText: 'اسم الصنف أو الباركود',
                            prefixIcon: Icon(Icons.search),
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          onChanged: (value) {
                            setDialogState(() {
                              search = value.trim().toLowerCase();
                            });
                          },
                        ),
                        const SizedBox(height: 10),
                        Expanded(
                          child: Builder(
                            builder: (context) {
                              final filtered = products.where((product) {
                                if (search.isEmpty) return true;
                                return product.name.toLowerCase().contains(
                                      search,
                                    ) ||
                                    product.barcode.toLowerCase().contains(
                                      search,
                                    ) ||
                                    product.code.toLowerCase().contains(search);
                              }).toList();

                              if (filtered.isEmpty) {
                                return const Center(
                                  child: Text('لا توجد نتائج مطابقة'),
                                );
                              }

                              return ListView.separated(
                                itemCount: filtered.length,
                                separatorBuilder: (_, _) =>
                                    const Divider(height: 1),
                                itemBuilder: (context, index) {
                                  final product = filtered[index];
                                  final price = _invoiceType == 'sale'
                                      ? product.salePrice
                                      : product.purchasePrice;

                                  return ListTile(
                                    dense: true,
                                    title: Text(product.name),
                                    subtitle: Text(
                                      'الباركود: ${product.barcode.isEmpty ? '-' : product.barcode}',
                                    ),
                                    trailing: Text(
                                      _money(price),
                                      style: const TextStyle(
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    onTap: () {
                                      Navigator.pop(dialogContext, product);
                                    },
                                  );
                                },
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('إلغاء'),
                    ),
                  ],
                );
              },
            ),
          );
        },
      );

      if (selected != null && mounted) {
        await _editProductLine(selected);
      }
    } catch (error) {
      if (mounted) _message('تعذر تحميل الأصناف: $error');
    }
  }

  Future<void> _editProductLine(ProductRecord product) async {
    final basePrice = _invoiceType == 'sale'
        ? product.salePrice
        : product.purchasePrice;

    final units = <_InvoiceUnit>[
      _InvoiceUnit(product.unit, 1, basePrice),
      if (product.unit2.trim().isNotEmpty && product.unit2Factor > 0)
        _InvoiceUnit(
          product.unit2,
          product.unit2Factor,
          _invoiceType == 'sale'
              ? (product.unit2SalePrice > 0
                    ? product.unit2SalePrice
                    : product.salePrice * product.unit2Factor)
              : product.purchasePrice * product.unit2Factor,
        ),
      if (product.unit3.trim().isNotEmpty && product.unit3Factor > 0)
        _InvoiceUnit(
          product.unit3,
          product.unit3Factor,
          _invoiceType == 'sale'
              ? (product.unit3SalePrice > 0
                    ? product.unit3SalePrice
                    : product.salePrice * product.unit3Factor)
              : product.purchasePrice * product.unit3Factor,
        ),
    ];

    final defaultIndex = (product.defaultUnit - 1).clamp(0, units.length - 1);

    final quantity = TextEditingController(text: '1');
    final price = TextEditingController(
      text: units[defaultIndex].price.toString(),
    );
    final discount = TextEditingController(text: '0');
    var selectedUnit = defaultIndex;

    final result = await showDialog<InvoiceLineDraft>(
      context: context,
      builder: (dialogContext) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: Text(product.name),
                content: SizedBox(
                  width: 420,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DropdownButtonFormField<int>(
                          key: ValueKey(selectedUnit),
                          initialValue: selectedUnit,
                          decoration: const InputDecoration(
                            labelText: 'الوحدة',
                            border: OutlineInputBorder(),
                          ),
                          items: List.generate(
                            units.length,
                            (index) => DropdownMenuItem(
                              value: index,
                              child: Text(units[index].name),
                            ),
                          ),
                          onChanged: (value) {
                            if (value == null) return;
                            setDialogState(() {
                              selectedUnit = value;
                              price.text = units[value].price.toString();
                            });
                          },
                        ),
                        const SizedBox(height: 10),
                        _input(
                          quantity,
                          'الكمية',
                          keyboard: TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _input(
                          price,
                          'سعر الوحدة',
                          keyboard: TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _input(
                          discount,
                          'خصم البند',
                          keyboard: TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('إلغاء'),
                  ),
                  FilledButton(
                    onPressed: () {
                      final qty = _number(quantity.text);
                      final unitPrice = _number(price.text);
                      final itemDiscount = _number(discount.text);

                      if (qty <= 0 ||
                          unitPrice < 0 ||
                          itemDiscount < 0 ||
                          itemDiscount > qty * unitPrice) {
                        return;
                      }

                      final unit = units[selectedUnit];
                      Navigator.pop(
                        dialogContext,
                        InvoiceLineDraft(
                          productId: product.id,
                          itemName: product.name,
                          barcode: product.barcode,
                          quantity: qty,
                          unit: unit.name,
                          unitFactor: unit.factor,
                          unitPrice: unitPrice,
                          discountAmount: itemDiscount,
                          storeId: _storeId ?? product.defaultStoreId,
                          currencyCode: product.currencyCode,
                        ),
                      );
                    },
                    child: const Text('إضافة'),
                  ),
                ],
              );
            },
          ),
        );
      },
    );

    quantity.dispose();
    price.dispose();
    discount.dispose();

    if (result != null && mounted) {
      setState(() => _items.add(result));
    }
  }

  Future<void> _addFreeLine() async {
    final name = TextEditingController();
    final quantity = TextEditingController(text: '1');
    final price = TextEditingController(text: '0');
    final discount = TextEditingController(text: '0');

    final result = await showDialog<InvoiceLineDraft>(
      context: context,
      builder: (dialogContext) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('إضافة بند حر'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: name,
                      decoration: const InputDecoration(
                        labelText: 'بيان الصنف أو الخدمة',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _input(quantity, 'الكمية'),
                    const SizedBox(height: 10),
                    _input(price, 'السعر'),
                    const SizedBox(height: 10),
                    _input(discount, 'الخصم'),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () {
                  final qty = _number(quantity.text);
                  final unitPrice = _number(price.text);
                  final itemDiscount = _number(discount.text);

                  if (name.text.trim().isEmpty ||
                      qty <= 0 ||
                      unitPrice < 0 ||
                      itemDiscount < 0 ||
                      itemDiscount > qty * unitPrice) {
                    return;
                  }

                  Navigator.pop(
                    dialogContext,
                    InvoiceLineDraft(
                      itemName: name.text.trim(),
                      quantity: qty,
                      unitPrice: unitPrice,
                      discountAmount: itemDiscount,
                      currencyCode: _currencyCode,
                      storeId: _storeId,
                    ),
                  );
                },
                child: const Text('إضافة'),
              ),
            ],
          ),
        );
      },
    );

    name.dispose();
    quantity.dispose();
    price.dispose();
    discount.dispose();

    if (result != null && mounted) {
      setState(() => _items.add(result));
    }
  }

  Future<void> _editLine(int index) async {
    final current = _items[index];
    final quantity = TextEditingController(text: current.quantity.toString());
    final price = TextEditingController(text: current.unitPrice.toString());
    final discount = TextEditingController(
      text: current.discountAmount.toString(),
    );

    final result = await showDialog<InvoiceLineDraft>(
      context: context,
      builder: (dialogContext) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: Text(current.itemName),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _input(quantity, 'الكمية'),
                const SizedBox(height: 10),
                _input(price, 'سعر الوحدة'),
                const SizedBox(height: 10),
                _input(discount, 'الخصم'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () {
                  final qty = _number(quantity.text);
                  final unitPrice = _number(price.text);
                  final itemDiscount = _number(discount.text);

                  if (qty <= 0 ||
                      unitPrice < 0 ||
                      itemDiscount < 0 ||
                      itemDiscount > qty * unitPrice) {
                    return;
                  }

                  Navigator.pop(
                    dialogContext,
                    InvoiceLineDraft(
                      productId: current.productId,
                      itemName: current.itemName,
                      barcode: current.barcode,
                      quantity: qty,
                      unit: current.unit,
                      unitFactor: current.unitFactor,
                      unitPrice: unitPrice,
                      discountAmount: itemDiscount,
                      description: current.description,
                      storeId: current.storeId,
                      currencyCode: current.currencyCode,
                    ),
                  );
                },
                child: const Text('حفظ التعديل'),
              ),
            ],
          ),
        );
      },
    );

    quantity.dispose();
    price.dispose();
    discount.dispose();

    if (result != null && mounted) {
      setState(() => _items[index] = result);
    }
  }

  Future<void> _saveInvoice() async {
    if (_saving) return;

    if (!_formKey.currentState!.validate()) return;

    if (_items.isEmpty) {
      _message('أضف بندًا واحدًا على الأقل.');
      return;
    }

    if (_paymentType == 'credit' && _accountId == null) {
      _message('اختر العميل أو المورد للفاتورة الآجلة.');
      return;
    }

    final paid = _paymentType == 'cash'
        ? _total
        : _number(_paidController.text);

    if (paid < 0 || paid > _total + 0.000001) {
      _message('المبلغ المدفوع يجب ألا يتجاوز إجمالي الفاتورة.');
      return;
    }

    setState(() => _saving = true);

    try {
      final result = await _invoiceRepository.saveInvoice(
        InvoiceDraft(
          invoiceType: _invoiceType,
          invoiceMode: _invoiceMode,
          paymentType: _paymentType,
          accountId: _accountId,
          cashboxId: _cashboxId,
          storeId: _storeId,
          invoiceDate: _invoiceDate.toIso8601String(),
          currencyCode: _currencyCode,
          description: _descriptionController.text.trim(),
          discountAmount: _headerDiscount,
          taxEnabled: _taxEnabled,
          taxPercent: _taxPercent,
          taxAfterDiscount: _taxAfterDiscount,
          multiCurrencyEnabled: _multiCurrencyEnabled,
          paidAmount: paid,
          items: List<InvoiceLineDraft>.from(_items),
        ),
      );

      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              icon: const Icon(
                Icons.check_circle_outline,
                color: AppColors.success,
                size: 42,
              ),
              title: const Text('تم حفظ الفاتورة'),
              content: Text(
                'رقم الفاتورة: ${result.invoiceNumber}\n'
                'الإجمالي: ${_money(result.total)}\n'
                'المتبقي: ${_money(result.remainingAmount)}',
                textAlign: TextAlign.center,
              ),
              actions: [
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('موافق'),
                ),
              ],
            ),
          );
        },
      );

      if (mounted) Navigator.pop(context, result.id);
    } catch (error) {
      if (mounted) _message('تعذر حفظ الفاتورة: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message, textAlign: TextAlign.center),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Widget _input(
    TextEditingController controller,
    String label, {
    TextInputType keyboard = const TextInputType.numberWithOptions(
      decimal: true,
    ),
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      textDirection: TextDirection.ltr,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
    );
  }

  Widget _buildForm(InvoiceFormOptions options) {
    final accounts = _invoiceType == 'sale'
        ? options.customers
        : options.suppliers;

    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
        children: [
          _section(
            title: 'بيانات الفاتورة',
            icon: Icons.receipt_long_outlined,
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey(_invoiceType),
                        initialValue: _invoiceType,
                        decoration: const InputDecoration(
                          labelText: 'نوع الفاتورة',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'sale',
                            child: Text('مبيعات'),
                          ),
                          DropdownMenuItem(
                            value: 'purchase',
                            child: Text('مشتريات'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() {
                            _invoiceType = value;
                            _accountId = null;
                            _items.clear();
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey(_paymentType),
                        initialValue: _paymentType,
                        decoration: const InputDecoration(
                          labelText: 'طريقة الدفع',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: const [
                          DropdownMenuItem(value: 'cash', child: Text('نقدي')),
                          DropdownMenuItem(value: 'credit', child: Text('آجل')),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _paymentType = value);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _chooseDate,
                        icon: const Icon(Icons.calendar_month_outlined),
                        label: Text(
                          '${_invoiceDate.year}/'
                          '${_invoiceDate.month.toString().padLeft(2, '0')}/'
                          '${_invoiceDate.day.toString().padLeft(2, '0')}',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey(_invoiceMode),
                        initialValue: _invoiceMode,
                        decoration: const InputDecoration(
                          labelText: 'نوع المحتوى',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'items',
                            child: Text('أصناف'),
                          ),
                          DropdownMenuItem(
                            value: 'free',
                            child: Text('فاتورة حرة'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() {
                            _invoiceMode = value;
                            _items.clear();
                          });
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int?>(
                  key: ValueKey('account_${_invoiceType}_$_accountId'),
                  initialValue: _accountId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: _invoiceType == 'sale' ? 'العميل' : 'المورد',
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: [
                    DropdownMenuItem<int?>(
                      value: null,
                      child: Text(
                        _invoiceType == 'sale' ? 'بدون عميل' : 'بدون مورد',
                      ),
                    ),
                    ...accounts.map(
                      (account) => DropdownMenuItem<int?>(
                        value: account.id,
                        child: Text(
                          '${account.code} - ${account.name}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) => setState(() => _accountId = value),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int?>(
                        key: ValueKey('cashbox_$_cashboxId'),
                        initialValue: _cashboxId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'الصندوق النقدي',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('بدون صندوق'),
                          ),
                          ...options.cashboxes.map(
                            (cashbox) => DropdownMenuItem<int?>(
                              value: cashbox.id,
                              child: Text(
                                cashbox.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (value) {
                          setState(() => _cashboxId = value);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<int?>(
                        key: ValueKey('store_$_storeId'),
                        initialValue: _storeId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'المخزن',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('بدون مخزن'),
                          ),
                          ...options.stores.map(
                            (store) => DropdownMenuItem<int?>(
                              value: store.id,
                              child: Text(
                                store.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (value) {
                          setState(() => _storeId = value);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _descriptionController,
                  decoration: const InputDecoration(
                    labelText: 'البيان والملاحظات',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'العملة: $_currencyCode',
                    style: const TextStyle(
                      color: Colors.blueGrey,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _section(
            title: 'محتويات الفاتورة',
            icon: Icons.inventory_2_outlined,
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _invoiceMode == 'items'
                            ? _openProductPicker
                            : _addFreeLine,
                        icon: const Icon(Icons.add),
                        label: Text(
                          _invoiceMode == 'items'
                              ? 'اختيار صنف'
                              : 'إضافة بند حر',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'دليل الأصناف',
                      onPressed: _openProductCatalog,
                      icon: const Icon(Icons.inventory_outlined),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(18),
                    child: Text(
                      'لم تتم إضافة أي بنود بعد',
                      style: TextStyle(color: Colors.blueGrey),
                    ),
                  )
                else
                  ...List.generate(_items.length, (index) {
                    final item = _items[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 7),
                      child: ListTile(
                        dense: true,
                        onTap: () => _editLine(index),
                        title: Text(
                          item.itemName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${item.quantity} ${item.unit} × '
                          '${item.unitPrice.toStringAsFixed(2)}'
                          '${item.discountAmount > 0 ? ' • خصم ${item.discountAmount}' : ''}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _money(item.netBeforeInvoiceDiscount),
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            IconButton(
                              tooltip: 'حذف البند',
                              onPressed: () {
                                setState(() => _items.removeAt(index));
                              },
                              icon: const Icon(
                                Icons.delete_outline,
                                color: AppColors.danger,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                if (_items.isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => setState(_items.clear),
                      icon: const Icon(Icons.clear_all),
                      label: const Text('مسح البنود'),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _section(
            title: 'الخصم والضريبة',
            icon: Icons.calculate_outlined,
            child: Column(
              children: [
                if (_discountEnabled)
                  _input(_discountController, 'خصم الفاتورة'),
                if (_discountEnabled) const SizedBox(height: 10),
                if (_taxEnabled)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'نسبة الضريبة',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                      SizedBox(
                        width: 100,
                        child: Text(
                          '${_taxPercent.toStringAsFixed(2)}%',
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                if (_taxEnabled && _taxAfterDiscount)
                  const Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      'تحتسب الضريبة بعد خصم الفاتورة',
                      style: TextStyle(fontSize: 11, color: Colors.blueGrey),
                    ),
                  ),
                const SizedBox(height: 8),
                _summaryRow('إجمالي البنود', _money(_subtotal)),
                _summaryRow('خصم البنود', _money(_itemDiscount)),
                if (_discountEnabled)
                  _summaryRow('خصم الفاتورة', _money(_headerDiscount)),
                if (_taxEnabled) _summaryRow('الضريبة', _money(_taxAmount)),
                const Divider(height: 18),
                _summaryRow('الإجمالي النهائي', _money(_total), bold: true),
              ],
            ),
          ),
          if (_paymentType == 'credit') ...[
            const SizedBox(height: 12),
            _section(
              title: 'السداد',
              icon: Icons.payments_outlined,
              child: _input(_paidController, 'المبلغ المدفوع'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _section({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Card(
      elevation: 1,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: Color(0xFFE3E8EF)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: AppColors.primary, size: 20),
                const SizedBox(width: 7),
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
            const Divider(height: 18),
            child,
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          Text(
            value,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              color: bold ? AppColors.primary : null,
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              fontSize: bold ? 16 : 13,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _invoiceType == 'sale' ? 'فاتورة مبيعات' : 'فاتورة مشتريات',
          ),
          actions: [
            IconButton(
              tooltip: 'دليل الأصناف',
              onPressed: _openProductCatalog,
              icon: const Icon(Icons.inventory_2_outlined),
            ),
          ],
        ),
        body: FutureBuilder<InvoiceFormOptions>(
          future: _optionsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'تعذر تحميل بيانات الفاتورة:\n${snapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            return _buildForm(snapshot.data!);
          },
        ),
        bottomNavigationBar: SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFE2E8EF))),
            ),
            child: FilledButton.icon(
              onPressed: _saving ? null : _saveInvoice,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_saving ? 'جارٍ الحفظ...' : 'حفظ الفاتورة'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                backgroundColor: AppColors.primary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InvoiceUnit {
  const _InvoiceUnit(this.name, this.factor, this.price);

  final String name;
  final double factor;
  final double price;
}
