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
      version: 3,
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

    final rootCashbox = accounts.where((a) => a.code == '4000');

    final cashboxRootId = rootCashbox.isEmpty ? null : rootCashbox.first.id;

    final cashboxes = accounts.where((a) {
      return a.isActive &&
          a.id != null &&
          a.parentId == cashboxRootId &&
          a.code != '4000';
    }).toList();

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final screenHeight = MediaQuery.of(dialogContext).size.height;

        return Directionality(
          textDirection: TextDirection.rtl,
          child: Dialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 20,
            ),
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 560,
                maxHeight: screenHeight * 0.90,
              ),
              child: StatefulBuilder(
                builder: (context, setDialogState) {
                  final primaryColor = const Color(0xFF1769AA);

                  Widget sectionTitle(String title, IconData icon) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10, top: 8),
                      child: Row(
                        children: [
                          Icon(icon, color: primaryColor, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            title,
                            style: TextStyle(
                              color: primaryColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  Widget choiceRow({
                    required String title,
                    required String value,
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
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 5),
                        RadioGroup<String>(
                          groupValue: selected,
                          onChanged: (newValue) {
                            if (newValue != null) onChanged(newValue);
                          },
                          child: Wrap(
                            spacing: 5,
                            runSpacing: 2,
                            children: List.generate(values.length, (index) {
                              final itemValue = values[index];

                              return InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => onChanged(itemValue),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                    vertical: 4,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Radio<String>(
                                        value: itemValue,
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      Text(
                                        labels[index],
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                      ],
                    );
                  }

                  return SizedBox(
                    width: double.infinity,
                    height: screenHeight * 0.86,
                    child: Column(
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 15,
                          ),
                          decoration: const BoxDecoration(
                            color: Color(0xFF1769AA),
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(18),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.account_balance_wallet_outlined,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  account == null
                                      ? 'إضافة حساب جديد'
                                      : 'تعديل الحساب',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 17,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'إغلاق',
                                onPressed: isSaving
                                    ? null
                                    : () => Navigator.pop(context, false),
                                icon: const Icon(
                                  Icons.close,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Form(
                            key: formKey,
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                12,
                                16,
                                18,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  sectionTitle(
                                    'البيانات الأساسية',
                                    Icons.person_outline,
                                  ),
                                  DropdownButtonFormField<int?>(
                                    initialValue: selectedParent,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      labelText: 'الحساب الرئيسي',
                                      prefixIcon: Icon(
                                        Icons.account_tree_outlined,
                                      ),
                                      border: OutlineInputBorder(),
                                    ),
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
                                    onChanged: (value) {
                                      setDialogState(
                                        () => selectedParent = value,
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: codeController,
                                    keyboardType: TextInputType.number,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'رقم الحساب',
                                      prefixIcon: Icon(Icons.numbers),
                                      border: OutlineInputBorder(),
                                    ),
                                    validator: (value) {
                                      if (value == null ||
                                          value.trim().isEmpty) {
                                        return 'أدخل رقم الحساب';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: nameController,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'اسم الحساب',
                                      prefixIcon: Icon(Icons.account_balance),
                                      border: OutlineInputBorder(),
                                    ),
                                    validator: (value) {
                                      if (value == null ||
                                          value.trim().isEmpty) {
                                        return 'أدخل اسم الحساب';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: phoneController,
                                    keyboardType: TextInputType.phone,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'رقم الهاتف',
                                      prefixIcon: Icon(Icons.phone_outlined),
                                      hintText: '05xxxxxxxx',
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  CheckboxListTile(
                                    value: debtStatementEnabled,
                                    contentPadding: EdgeInsets.zero,
                                    controlAffinity:
                                        ListTileControlAffinity.leading,
                                    title: const Text(
                                      'إضافة كشف مديونية الحساب',
                                      style: TextStyle(fontSize: 14),
                                    ),
                                    onChanged: (value) {
                                      setDialogState(
                                        () => debtStatementEnabled =
                                            value ?? false,
                                      );
                                    },
                                  ),
                                  TextFormField(
                                    controller: notesController,
                                    minLines: 2,
                                    maxLines: 4,
                                    decoration: const InputDecoration(
                                      labelText: 'الملاحظات',
                                      prefixIcon: Icon(Icons.notes_outlined),
                                      alignLabelWithHint: true,
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  sectionTitle(
                                    'إعدادات الحساب',
                                    Icons.settings_outlined,
                                  ),
                                  DropdownButtonFormField<int?>(
                                    initialValue: selectedCashbox,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      labelText: 'الصندوق النقدي الافتراضي',
                                      prefixIcon: Icon(
                                        Icons.account_balance_wallet_outlined,
                                      ),
                                      border: OutlineInputBorder(),
                                    ),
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
                                    onChanged: (value) {
                                      setDialogState(
                                        () => selectedCashbox = value,
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 14),
                                  DropdownButtonFormField<String>(
                                    initialValue: selectedType,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      labelText: 'التصنيف المحاسبي',
                                      prefixIcon: Icon(Icons.category_outlined),
                                      border: OutlineInputBorder(),
                                    ),
                                    items: types.entries.map((entry) {
                                      return DropdownMenuItem<String>(
                                        value: entry.key,
                                        child: Text(entry.value),
                                      );
                                    }).toList(),
                                    onChanged: (value) {
                                      if (value != null) {
                                        setDialogState(
                                          () => selectedType = value,
                                        );
                                      }
                                    },
                                  ),
                                  const SizedBox(height: 14),
                                  choiceRow(
                                    title: 'نوع الحساب',
                                    value: selectedCategory,
                                    selected: selectedCategory,
                                    values: const [
                                      'financial',
                                      'weights',
                                      'combined',
                                    ],
                                    labels: const ['مالي', 'أوزان', 'الجمع'],
                                    onChanged: (value) {
                                      setDialogState(
                                        () => selectedCategory = value,
                                      );
                                    },
                                  ),
                                  const Divider(height: 24),
                                  sectionTitle(
                                    'إعداد إرسال الرسائل والإشعارات',
                                    Icons.notifications_active_outlined,
                                  ),
                                  choiceRow(
                                    title: 'وسيلة الإرسال',
                                    value: selectedMessageChannel,
                                    selected: selectedMessageChannel,
                                    values: const ['sms', 'whatsapp'],
                                    labels: const ['SMS', 'واتساب'],
                                    onChanged: (value) {
                                      setDialogState(
                                        () => selectedMessageChannel = value,
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 10),
                                  choiceRow(
                                    title: 'سياسة إرسال الرسائل',
                                    value: selectedMessagePolicy,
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
                                    onChanged: (value) {
                                      setDialogState(
                                        () => selectedMessagePolicy = value,
                                      );
                                    },
                                  ),
                                  const Divider(height: 24),
                                  sectionTitle(
                                    'الرصيد السابق',
                                    Icons.account_balance_outlined,
                                  ),
                                  CheckboxListTile(
                                    value: openingBalanceEnabled,
                                    contentPadding: EdgeInsets.zero,
                                    controlAffinity:
                                        ListTileControlAffinity.leading,
                                    title: const Text(
                                      'إضافة رصيد افتتاحي أو رصيد سابق',
                                      style: TextStyle(fontSize: 14),
                                    ),
                                    onChanged: (value) {
                                      setDialogState(() {
                                        openingBalanceEnabled = value ?? false;
                                        if (!openingBalanceEnabled) {
                                          balanceController.text = '0';
                                        }
                                      });
                                    },
                                  ),
                                  if (openingBalanceEnabled) ...[
                                    const SizedBox(height: 6),
                                    TextFormField(
                                      controller: balanceController,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                            signed: true,
                                          ),
                                      decoration: const InputDecoration(
                                        labelText: 'قيمة الرصيد الافتتاحي',
                                        prefixIcon: Icon(
                                          Icons.payments_outlined,
                                        ),
                                        border: OutlineInputBorder(),
                                      ),
                                      validator: (value) {
                                        if (!openingBalanceEnabled) {
                                          return null;
                                        }
                                        if (value == null ||
                                            value.trim().isEmpty ||
                                            double.tryParse(value.trim()) ==
                                                null) {
                                          return 'أدخل رصيدًا صحيحًا';
                                        }
                                        return null;
                                      },
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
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
                                    backgroundColor: const Color(0xFF1769AA),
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
                                          width: 17,
                                          height: 17,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(Icons.save_outlined),
                                  label: const Text('حفظ'),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: OutlinedButton.icon(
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
                                  icon: const Icon(Icons.ondemand_video),
                                  label: const Text('شرح'),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: TextButton.icon(
                                  onPressed: isSaving
                                      ? null
                                      : () => Navigator.pop(context, false),
                                  icon: const Icon(Icons.close),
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
