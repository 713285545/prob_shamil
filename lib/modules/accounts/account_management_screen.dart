import '../invoices/invoice_database.dart';

import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;

class AccountRecord {
  final int? id;
  final String code;
  final String name;
  final String type;
  final int? parentId;
  final double openingBalance;
  final bool isActive;
  final String messagePolicy;
  final String phone;
  final String notes;
  final String accountCategory;
  final int? defaultCashboxId;
  final bool debtStatementEnabled;
  final String messageChannel;
  final bool openingBalanceEnabled;

  const AccountRecord({
    this.id,
    required this.code,
    required this.name,
    required this.type,
    this.parentId,
    this.openingBalance = 0,
    this.isActive = true,
    this.messagePolicy = 'confirm',
    this.phone = '',
    this.notes = '',
    this.accountCategory = 'financial',
    this.defaultCashboxId,
    this.debtStatementEnabled = false,
    this.messageChannel = 'whatsapp',
    this.openingBalanceEnabled = false,
  });

  factory AccountRecord.fromMap(Map<String, Object?> map) {
    return AccountRecord(
      id: map['id'] as int,
      code: map['code'] as String,
      name: map['name'] as String,
      type: map['type'] as String,
      parentId: map['parent_id'] as int?,
      openingBalance: (map['opening_balance'] as num).toDouble(),
      isActive: (map['is_active'] as int) == 1,
      messagePolicy: map['message_policy'] as String? ?? 'confirm',
      phone: map['phone'] as String? ?? '',
      notes: map['notes'] as String? ?? '',
      accountCategory: map['account_category'] as String? ?? 'financial',
      defaultCashboxId: map['default_cashbox_id'] as int?,
      debtStatementEnabled: (map['debt_statement_enabled'] as int? ?? 0) == 1,
      messageChannel: map['message_channel'] as String? ?? 'whatsapp',
      openingBalanceEnabled: (map['opening_balance_enabled'] as int? ?? 1) == 1,
    );
  }

  Map<String, Object?> toMap() => {
    'code': code,
    'name': name,
    'type': type,
    'parent_id': parentId,
    'opening_balance': openingBalance,
    'is_active': isActive ? 1 : 0,
    'message_policy': messagePolicy,
    'phone': phone,
    'notes': notes,
    'account_category': accountCategory,
    'default_cashbox_id': defaultCashboxId,
    'debt_statement_enabled': debtStatementEnabled ? 1 : 0,
    'message_channel': messageChannel,
    'opening_balance_enabled': openingBalanceEnabled ? 1 : 0,
  };
}

class AccountsDatabase {
  AccountsDatabase._();

  static final AccountsDatabase instance = AccountsDatabase._();
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;

    final dbPath = p.join(await getDatabasesPath(), 'prob_shamil.db');

    _database = await openDatabase(
      dbPath,
      version: 6,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE accounts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            code TEXT NOT NULL UNIQUE,
            name TEXT NOT NULL,
            type TEXT NOT NULL,
            parent_id INTEGER,
            opening_balance REAL NOT NULL DEFAULT 0,
            is_active INTEGER NOT NULL DEFAULT 1,
            message_policy TEXT NOT NULL DEFAULT 'confirm',
            phone TEXT NOT NULL DEFAULT '',
            notes TEXT NOT NULL DEFAULT '',
            account_category TEXT NOT NULL DEFAULT 'financial',
            default_cashbox_id INTEGER,
            debt_statement_enabled INTEGER NOT NULL DEFAULT 0,
            message_channel TEXT NOT NULL DEFAULT 'whatsapp',
            opening_balance_enabled INTEGER NOT NULL DEFAULT 0,
            FOREIGN KEY(parent_id) REFERENCES accounts(id)
          )
        ''');

        final batch = db.batch();
        final defaults = [
          ['1000', 'الحسابات الشخصية', 'asset'],
          ['2000', 'العملاء', 'asset'],
          ['3000', 'الموردون', 'liability'],
          ['4000', 'الصناديق والبنوك', 'asset'],
          ['5000', 'المبيعات', 'revenue'],
          ['6000', 'المشتريات', 'expense'],
        ];

        for (final item in defaults) {
          batch.insert('accounts', {
            'code': item[0],
            'name': item[1],
            'type': item[2],
            'opening_balance': 0.0,
            'is_active': 1,
          });
        }

        await batch.commit(noResult: true);
        await InvoiceDatabase.createSchema(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            "ALTER TABLE accounts ADD COLUMN message_policy TEXT NOT NULL DEFAULT 'confirm'",
          );
        }

        if (oldVersion < 3) {
          await db.execute(
            "ALTER TABLE accounts ADD COLUMN phone TEXT NOT NULL DEFAULT ''",
          );
          await db.execute(
            "ALTER TABLE accounts ADD COLUMN notes TEXT NOT NULL DEFAULT ''",
          );
          await db.execute(
            "ALTER TABLE accounts ADD COLUMN account_category TEXT NOT NULL DEFAULT 'financial'",
          );
          await db.execute(
            'ALTER TABLE accounts ADD COLUMN default_cashbox_id INTEGER',
          );
          await db.execute(
            'ALTER TABLE accounts ADD COLUMN debt_statement_enabled INTEGER NOT NULL DEFAULT 0',
          );
          await db.execute(
            "ALTER TABLE accounts ADD COLUMN message_channel TEXT NOT NULL DEFAULT 'whatsapp'",
          );
          // القيمة 1 للموجود مسبقاً للمحافظة على دلالة أرصدته المحفوظة.
          await db.execute(
            'ALTER TABLE accounts ADD COLUMN opening_balance_enabled INTEGER NOT NULL DEFAULT 1',
          );
        }
        if (oldVersion < 4) {
          await InvoiceDatabase.createSchema(db);
        }
        if (oldVersion < 5) {
          await InvoiceDatabase.upgradeToVersion5(db);
        }
        if (oldVersion < 6) {
          await InvoiceDatabase.upgradeToVersion6(db);
        }
      },
    );

    return _database!;
  }

  Future<List<AccountRecord>> getAll() async {
    final db = await database;
    final rows = await db.query('accounts', orderBy: 'code ASC');
    return rows.map(AccountRecord.fromMap).toList();
  }

  Future<void> save(AccountRecord account) async {
    final db = await database;

    await db.transaction((txn) async {
      if (account.id == null) {
        await txn.insert('accounts', account.toMap());
      } else {
        await txn.update(
          'accounts',
          account.toMap(),
          where: 'id = ?',
          whereArgs: [account.id],
        );
      }
    });
  }

  Future<bool> codeExists(String code, int? excludedId) async {
    final db = await database;

    final rows = await db.query(
      'accounts',
      columns: ['id'],
      where: excludedId == null ? 'code = ?' : 'code = ? AND id != ?',
      whereArgs: excludedId == null ? [code] : [code, excludedId],
      limit: 1,
    );

    return rows.isNotEmpty;
  }
}

class AccountManagementScreen extends StatefulWidget {
  const AccountManagementScreen({super.key});

  @override
  State<AccountManagementScreen> createState() =>
      _AccountManagementScreenState();
}

class _AccountManagementScreenState extends State<AccountManagementScreen> {
  final searchController = TextEditingController();

  List<AccountRecord> accounts = [];
  bool loading = true;
  String filter = 'all';

  static const types = {
    'asset': 'أصول',
    'liability': 'التزامات',
    'equity': 'حقوق ملكية',
    'revenue': 'إيرادات',
    'expense': 'مصروفات',
  };

  @override
  void initState() {
    super.initState();
    loadAccounts();
    searchController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> loadAccounts() async {
    try {
      final result = await AccountsDatabase.instance.getAll();

      if (!mounted) return;

      setState(() {
        accounts = result;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => loading = false);

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('تعذر تحميل الحسابات: $e')));
    }
  }

  List<int> descendantsOf(int id) {
    final result = <int>{};
    var changed = true;

    while (changed) {
      changed = false;

      for (final account in accounts) {
        if (account.parentId != null &&
            (account.parentId == id || result.contains(account.parentId)) &&
            account.id != null &&
            result.add(account.id!)) {
          changed = true;
        }
      }
    }

    return result.toList();
  }

  Future<void> openEditor([AccountRecord? account]) async {
    final formKey = GlobalKey<FormState>();
    final codeController = TextEditingController(text: account?.code ?? '');
    final nameController = TextEditingController(text: account?.name ?? '');
    final phoneController = TextEditingController(text: account?.phone ?? '');
    final notesController = TextEditingController(text: account?.notes ?? '');
    final balanceController = TextEditingController(
      text: account?.openingBalance.toString() ?? '0',
    );

    String selectedType = account?.type ?? 'asset';
    String selectedCategory = account?.accountCategory ?? 'financial';
    String selectedMessagePolicy = account?.messagePolicy ?? 'confirm';
    String selectedMessageChannel = account?.messageChannel ?? 'whatsapp';
    int? selectedParent = account?.parentId;
    int? selectedCashbox = account?.defaultCashboxId;
    bool debtStatementEnabled = account?.debtStatementEnabled ?? false;
    bool openingBalanceEnabled = account?.openingBalanceEnabled ?? false;
    bool isSaving = false;

    final excluded = account?.id == null
        ? <int>[]
        : [account!.id!, ...descendantsOf(account.id!)];

    final roots = accounts.where((a) => a.code == '4000');
    final cashboxRootId = roots.isEmpty ? null : roots.first.id;
    final cashboxes = accounts
        .where(
          (a) =>
              a.isActive &&
              a.id != null &&
              a.parentId == cashboxRootId &&
              a.code != '4000',
        )
        .toList();

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final size = MediaQuery.of(dialogContext).size;
        final primary = const Color(0xFF1769AA);
        final compact = size.width < 390;
        final gap = compact ? 5.0 : 7.0;

        InputDecoration decoration(String label, IconData icon) {
          return InputDecoration(
            labelText: label,
            prefixIcon: Icon(icon, size: 18),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 34,
              minHeight: 36,
            ),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 9,
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          );
        }

        Widget section(String title, IconData icon) {
          return Padding(
            padding: const EdgeInsets.only(top: 3, bottom: 5),
            child: Row(
              children: [
                Icon(icon, color: primary, size: 17),
                const SizedBox(width: 6),
                Text(
                  title,
                  style: TextStyle(
                    color: primary,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 8),
                const Expanded(child: Divider(height: 1)),
              ],
            ),
          );
        }

        Widget pair(Widget first, Widget second) {
          return Row(
            children: [
              Expanded(child: first),
              SizedBox(width: gap),
              Expanded(child: second),
            ],
          );
        }

        Widget compactField({
          required TextEditingController controller,
          required String label,
          required IconData icon,
          TextInputType? keyboardType,
          String? Function(String?)? validator,
        }) {
          return TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            validator: validator,
            style: const TextStyle(fontSize: 12),
            decoration: decoration(label, icon),
          );
        }

        Widget compactDropdown<T>({
          required String label,
          required IconData icon,
          required T? value,
          required List<DropdownMenuItem<T>> items,
          required ValueChanged<T?> onChanged,
        }) {
          return DropdownButtonFormField<T>(
            initialValue: value,
            isExpanded: true,
            style: const TextStyle(fontSize: 12, color: Colors.black87),
            decoration: decoration(label, icon),
            items: items,
            onChanged: onChanged,
          );
        }

        Widget choices({
          required String title,
          required String selected,
          required List<String> values,
          required List<String> labels,
          required ValueChanged<String> onChanged,
        }) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              RadioGroup<String>(
                groupValue: selected,
                onChanged: (v) {
                  if (v != null) onChanged(v);
                },
                child: Wrap(
                  spacing: 3,
                  runSpacing: 0,
                  children: List.generate(values.length, (i) {
                    return InkWell(
                      onTap: () => onChanged(values[i]),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Radio<String>(
                            value: values[i],
                            visualDensity: VisualDensity.compact,
                          ),
                          Text(labels[i], style: const TextStyle(fontSize: 11)),
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ],
          );
        }

        return Directionality(
          textDirection: TextDirection.rtl,
          child: Dialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 12,
            ),
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 620,
                maxHeight: size.height * 0.94,
              ),
              child: StatefulBuilder(
                builder: (context, setDialogState) {
                  return SizedBox(
                    width: size.width - 40,
                    height: size.height * 0.90,
                    child: Column(
                      children: [
                        Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 13),
                          decoration: const BoxDecoration(
                            color: Color(0xFF1769AA),
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(15),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.account_balance_wallet_outlined,
                                color: Colors.white,
                                size: 21,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  account == null
                                      ? 'إضافة حساب جديد'
                                      : 'تعديل الحساب',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: isSaving
                                    ? null
                                    : () => Navigator.pop(context, false),
                                icon: const Icon(
                                  Icons.close,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: compact ? 9 : 13,
                              vertical: 6,
                            ),
                            child: Form(
                              key: formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  section(
                                    'البيانات الأساسية',
                                    Icons.person_outline,
                                  ),
                                  compactDropdown<int?>(
                                    label: 'الحساب الرئيسي',
                                    icon: Icons.account_tree_outlined,
                                    value: selectedParent,
                                    items: [
                                      const DropdownMenuItem<int?>(
                                        value: null,
                                        child: Text('حساب رئيسي - بدون أب'),
                                      ),
                                      ...accounts
                                          .where(
                                            (a) =>
                                                a.isActive &&
                                                a.id != null &&
                                                !excluded.contains(a.id),
                                          )
                                          .map(
                                            (a) => DropdownMenuItem<int?>(
                                              value: a.id,
                                              child: Text(
                                                '${a.code} - ${a.name}',
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ),
                                    ],
                                    onChanged: (v) => setDialogState(
                                      () => selectedParent = v,
                                    ),
                                  ),
                                  SizedBox(height: gap),
                                  pair(
                                    compactField(
                                      controller: codeController,
                                      label: 'رقم الحساب',
                                      icon: Icons.numbers,
                                      keyboardType: TextInputType.number,
                                      validator: (v) =>
                                          v == null || v.trim().isEmpty
                                          ? 'أدخل رقم الحساب'
                                          : null,
                                    ),
                                    compactField(
                                      controller: nameController,
                                      label: 'اسم الحساب',
                                      icon: Icons.account_balance,
                                      validator: (v) =>
                                          v == null || v.trim().isEmpty
                                          ? 'أدخل اسم الحساب'
                                          : null,
                                    ),
                                  ),
                                  SizedBox(height: gap),
                                  pair(
                                    compactField(
                                      controller: phoneController,
                                      label: 'رقم الهاتف',
                                      icon: Icons.phone_outlined,
                                      keyboardType: TextInputType.phone,
                                    ),
                                    CheckboxListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      controlAffinity:
                                          ListTileControlAffinity.leading,
                                      visualDensity: VisualDensity.compact,
                                      value: debtStatementEnabled,
                                      title: const Text(
                                        'إضافة كشف مديونية الحساب',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                      onChanged: (v) => setDialogState(
                                        () => debtStatementEnabled = v ?? false,
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: gap),
                                  compactField(
                                    controller: notesController,
                                    label: 'الملاحظات',
                                    icon: Icons.notes_outlined,
                                  ),
                                  section(
                                    'إعدادات الحساب',
                                    Icons.settings_outlined,
                                  ),
                                  compactDropdown<int?>(
                                    label: 'الصندوق النقدي الافتراضي',
                                    icon: Icons.account_balance_wallet_outlined,
                                    value: selectedCashbox,
                                    items: [
                                      const DropdownMenuItem<int?>(
                                        value: null,
                                        child: Text('بدون صندوق افتراضي'),
                                      ),
                                      ...cashboxes.map(
                                        (a) => DropdownMenuItem<int?>(
                                          value: a.id,
                                          child: Text(
                                            '${a.code} - ${a.name}',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ),
                                    ],
                                    onChanged: (v) => setDialogState(
                                      () => selectedCashbox = v,
                                    ),
                                  ),
                                  SizedBox(height: gap),
                                  compactDropdown<String>(
                                    label: 'التصنيف المحاسبي',
                                    icon: Icons.category_outlined,
                                    value: selectedType,
                                    items: types.entries
                                        .map(
                                          (e) => DropdownMenuItem<String>(
                                            value: e.key,
                                            child: Text(e.value),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (v) {
                                      if (v != null) {
                                        setDialogState(() => selectedType = v);
                                      }
                                    },
                                  ),
                                  SizedBox(height: gap),
                                  choices(
                                    title: 'نوع الحساب',
                                    selected: selectedCategory,
                                    values: const [
                                      'financial',
                                      'weights',
                                      'combined',
                                    ],
                                    labels: const ['مالي', 'أوزان', 'الجمع'],
                                    onChanged: (v) => setDialogState(
                                      () => selectedCategory = v,
                                    ),
                                  ),
                                  section(
                                    'إعداد إرسال الرسائل والإشعارات',
                                    Icons.notifications_active_outlined,
                                  ),
                                  choices(
                                    title: 'وسيلة الإرسال',
                                    selected: selectedMessageChannel,
                                    values: const ['sms', 'whatsapp'],
                                    labels: const ['SMS', 'واتساب'],
                                    onChanged: (v) => setDialogState(
                                      () => selectedMessageChannel = v,
                                    ),
                                  ),
                                  choices(
                                    title: 'سياسة إرسال الرسائل',
                                    selected: selectedMessagePolicy,
                                    values: const [
                                      'automatic',
                                      'confirm',
                                      'never',
                                    ],
                                    labels: const [
                                      'تلقائي',
                                      'بعد التأكد',
                                      'لا ترسل',
                                    ],
                                    onChanged: (v) => setDialogState(
                                      () => selectedMessagePolicy = v,
                                    ),
                                  ),
                                  section(
                                    'الرصيد السابق',
                                    Icons.account_balance_outlined,
                                  ),
                                  pair(
                                    CheckboxListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      visualDensity: VisualDensity.compact,
                                      controlAffinity:
                                          ListTileControlAffinity.leading,
                                      value: openingBalanceEnabled,
                                      title: const Text(
                                        'إضافة رصيد افتتاحي أو سابق',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                      onChanged: (v) {
                                        setDialogState(() {
                                          openingBalanceEnabled = v ?? false;
                                          if (!openingBalanceEnabled) {
                                            balanceController.text = '0';
                                          }
                                        });
                                      },
                                    ),
                                    TextFormField(
                                      controller: balanceController,
                                      enabled: openingBalanceEnabled,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                            signed: true,
                                          ),
                                      style: const TextStyle(fontSize: 12),
                                      decoration: decoration(
                                        'قيمة الرصيد الافتتاحي',
                                        Icons.payments_outlined,
                                      ),
                                      validator: (v) {
                                        if (!openingBalanceEnabled) return null;
                                        if (v == null ||
                                            v.trim().isEmpty ||
                                            double.tryParse(v.trim()) == null) {
                                          return 'أدخل رصيدًا صحيحًا';
                                        }
                                        return null;
                                      },
                                    ),
                                  ),
                                  const Spacer(),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.fromLTRB(9, 6, 9, 8),
                          decoration: const BoxDecoration(
                            border: Border(
                              top: BorderSide(color: Color(0xFFE5EAF0)),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: primary,
                                    minimumSize: const Size(0, 40),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                    ),
                                  ),
                                  onPressed: isSaving
                                      ? null
                                      : () async {
                                          if (!formKey.currentState!
                                              .validate()) {
                                            return;
                                          }
                                          setDialogState(() => isSaving = true);
                                          try {
                                            final code = codeController.text
                                                .trim();
                                            final exists =
                                                await AccountsDatabase.instance
                                                    .codeExists(
                                                      code,
                                                      account?.id,
                                                    );
                                            if (!context.mounted) return;
                                            if (exists) {
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'رقم الحساب مستخدم مسبقًا',
                                                  ),
                                                ),
                                              );
                                              setDialogState(
                                                () => isSaving = false,
                                              );
                                              return;
                                            }
                                            final balance =
                                                openingBalanceEnabled
                                                ? double.parse(
                                                    balanceController.text
                                                        .trim(),
                                                  )
                                                : 0.0;
                                            await AccountsDatabase.instance
                                                .save(
                                                  AccountRecord(
                                                    id: account?.id,
                                                    code: code,
                                                    name: nameController.text
                                                        .trim(),
                                                    type: selectedType,
                                                    parentId: selectedParent,
                                                    openingBalance: balance,
                                                    isActive:
                                                        account?.isActive ??
                                                        true,
                                                    messagePolicy:
                                                        selectedMessagePolicy,
                                                    phone: phoneController.text
                                                        .trim(),
                                                    notes: notesController.text
                                                        .trim(),
                                                    accountCategory:
                                                        selectedCategory,
                                                    defaultCashboxId:
                                                        selectedCashbox,
                                                    debtStatementEnabled:
                                                        debtStatementEnabled,
                                                    messageChannel:
                                                        selectedMessageChannel,
                                                    openingBalanceEnabled:
                                                        openingBalanceEnabled,
                                                  ),
                                                );
                                            if (context.mounted) {
                                              Navigator.pop(context, true);
                                            }
                                          } catch (e) {
                                            if (!context.mounted) return;
                                            setDialogState(
                                              () => isSaving = false,
                                            );
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      'تعذر حفظ الحساب: $e',
                                                    ),
                                                  ),
                                                );
                                          }
                                        },
                                  icon: isSaving
                                      ? const SizedBox(
                                          width: 15,
                                          height: 15,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.save_outlined,
                                          size: 17,
                                        ),
                                  label: const Text('حفظ'),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 40),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                    ),
                                  ),
                                  onPressed: isSaving
                                      ? null
                                      : () {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'فيديو شرح الشاشة غير متوفر حاليًا',
                                                  ),
                                                ),
                                              );
                                        },
                                  icon: const Icon(
                                    Icons.ondemand_video,
                                    size: 17,
                                  ),
                                  label: const Text('شرح'),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: TextButton.icon(
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(0, 40),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                    ),
                                  ),
                                  onPressed: isSaving
                                      ? null
                                      : () => Navigator.pop(context, false),
                                  icon: const Icon(Icons.close, size: 17),
                                  label: const Text('إلغاء'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );

    codeController.dispose();
    nameController.dispose();
    phoneController.dispose();
    notesController.dispose();
    balanceController.dispose();

    if (result == true) {
      await loadAccounts();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('تم حفظ الحساب بنجاح')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = searchController.text.trim().toLowerCase();

    final visible = accounts.where((a) {
      final matchesSearch =
          query.isEmpty ||
          a.name.toLowerCase().contains(query) ||
          a.code.toLowerCase().contains(query);

      final matchesFilter = filter == 'all' || a.type == filter;

      return matchesSearch && matchesFilter;
    }).toList();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('إدارة الحسابات'),
          actions: [
            IconButton(
              tooltip: 'تحديث',
              onPressed: loadAccounts,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => openEditor(),
          icon: const Icon(Icons.add),
          label: const Text('إضافة حساب'),
        ),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                    child: TextField(
                      controller: searchController,
                      decoration: InputDecoration(
                        hintText: 'ابحث برقم الحساب أو اسمه',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: IconButton(
                          onPressed: searchController.clear,
                          icon: const Icon(Icons.clear),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 52,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      children: [
                        _filterChip('الكل', 'all'),
                        ...types.entries.map(
                          (e) => _filterChip(e.value, e.key),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        Text(
                          'عدد الحسابات: ${accounts.length}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const Spacer(),
                        Text(
                          'المعروض: ${visible.length}',
                          style: TextStyle(color: Colors.blueGrey),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: visible.isEmpty
                        ? const Center(
                            child: Text('لا توجد حسابات مطابقة للبحث'),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
                            itemCount: visible.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 7),
                            itemBuilder: (context, index) {
                              final a = visible[index];

                              final parent = accounts.where(
                                (item) => item.id == a.parentId,
                              );

                              final parentName = parent.isEmpty
                                  ? 'حساب رئيسي'
                                  : parent.first.name;

                              return Card(
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  side: const BorderSide(
                                    color: Color(0xFFE2E8F0),
                                  ),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: const Color(0xFFEAF2FC),
                                    child: Text(
                                      a.code,
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    a.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${types[a.type] ?? a.type} • $parentName\nالرصيد الافتتاحي: ${a.openingBalance.toStringAsFixed(2)}',
                                  ),
                                  isThreeLine: true,
                                  trailing: IconButton(
                                    tooltip: 'تعديل الحساب',
                                    onPressed: () => openEditor(a),
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      color: Color(0xFF1976D2),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _filterChip(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: filter == value,
        onSelected: (_) => setState(() => filter = value),
      ),
    );
  }
}
