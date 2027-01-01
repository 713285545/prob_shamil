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

  const AccountRecord({
    this.id,
    required this.code,
    required this.name,
    required this.type,
    this.parentId,
    this.openingBalance = 0,
    this.isActive = true,
    this.messagePolicy = 'confirm',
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
      messagePolicy: (map['message_policy'] as String?) ?? 'confirm',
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
      version: 2,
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
    if (account.id == null) {
      await db.insert('accounts', account.toMap());
    } else {
      await db.update(
        'accounts',
        account.toMap(),
        where: 'id = ?',
        whereArgs: [account.id],
      );
    }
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
    final balanceController = TextEditingController(
      text: account == null ? '0' : account.openingBalance.toString(),
    );

    String selectedType = account?.type ?? 'asset';
    int? selectedParent = account?.parentId;
    String selectedMessagePolicy = account?.messagePolicy ?? 'confirm';
    bool isSaving = false;

    final excluded = account?.id == null
        ? <int>[]
        : [account!.id!, ...descendantsOf(account.id!)];

    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (routeContext) => StatefulBuilder(
          builder: (pageContext, setPageState) => Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              appBar: AppBar(
                title: Text(
                  account == null ? 'إضافة حساب جديد' : 'تعديل الحساب',
                ),
              ),
              body: SafeArea(
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          account == null
                              ? 'بيانات الحساب الجديد'
                              : 'بيانات الحساب',
                          style: Theme.of(pageContext).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 18),
                        TextFormField(
                          controller: codeController,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'رقم الحساب',
                            prefixIcon: Icon(Icons.numbers),
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? 'أدخل رقم الحساب'
                              : null,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: nameController,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'اسم الحساب',
                            prefixIcon: Icon(Icons.account_balance),
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? 'أدخل اسم الحساب'
                              : null,
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          initialValue: selectedType,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'نوع الحساب',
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
                              setPageState(() => selectedType = value);
                            }
                          },
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<int?>(
                          initialValue: selectedParent,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'الحساب الأب (اختياري)',
                            prefixIcon: Icon(Icons.account_tree_outlined),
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
                                    child: Text('${a.code} - ${a.name}'),
                                  ),
                                ),
                          ],
                          onChanged: (value) {
                            setPageState(() => selectedParent = value);
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: balanceController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'الرصيد الافتتاحي',
                            prefixIcon: Icon(
                              Icons.account_balance_wallet_outlined,
                            ),
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return null;
                            }
                            return double.tryParse(value.trim()) == null
                                ? 'أدخل مبلغًا صحيحًا'
                                : null;
                          },
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          'إعداد إرسال الرسائل والإشعارات',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        RadioGroup<String>(
                          groupValue: selectedMessagePolicy,
                          onChanged: (value) {
                            if (value != null) {
                              setPageState(() => selectedMessagePolicy = value);
                            }
                          },
                          child: Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () => setPageState(
                                    () => selectedMessagePolicy = 'automatic',
                                  ),
                                  child: const Row(
                                    children: [
                                      Radio<String>(
                                        value: 'automatic',
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      Flexible(
                                        child: Text(
                                          'تلقائي',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Expanded(
                                child: InkWell(
                                  onTap: () => setPageState(
                                    () => selectedMessagePolicy = 'confirm',
                                  ),
                                  child: const Row(
                                    children: [
                                      Radio<String>(
                                        value: 'confirm',
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      Flexible(
                                        child: Text(
                                          'بعد التأكد',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Expanded(
                                child: InkWell(
                                  onTap: () => setPageState(
                                    () => selectedMessagePolicy = 'never',
                                  ),
                                  child: const Row(
                                    children: [
                                      Radio<String>(
                                        value: 'never',
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      Flexible(
                                        child: Text(
                                          'لا ترسل',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ),
              bottomNavigationBar: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: isSaving
                              ? null
                              : () async {
                                  if (!formKey.currentState!.validate()) {
                                    return;
                                  }

                                  setPageState(() => isSaving = true);
                                  final code = codeController.text.trim();

                                  try {
                                    final exists = await AccountsDatabase
                                        .instance
                                        .codeExists(code, account?.id);

                                    if (!pageContext.mounted) return;

                                    if (exists) {
                                      ScaffoldMessenger.of(pageContext)
                                          .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'رقم الحساب مستخدم مسبقًا',
                                              ),
                                            ),
                                          );
                                      setPageState(() => isSaving = false);
                                      return;
                                    }

                                    final balance =
                                        double.tryParse(
                                          balanceController.text.trim().isEmpty
                                              ? '0'
                                              : balanceController.text.trim(),
                                        ) ??
                                        0;

                                    await AccountsDatabase.instance.save(
                                      AccountRecord(
                                        id: account?.id,
                                        code: code,
                                        name: nameController.text.trim(),
                                        type: selectedType,
                                        parentId: selectedParent,
                                        openingBalance: balance,
                                        isActive: account?.isActive ?? true,
                                        messagePolicy: selectedMessagePolicy,
                                      ),
                                    );

                                    if (pageContext.mounted) {
                                      Navigator.pop(pageContext, true);
                                    }
                                  } catch (e) {
                                    if (pageContext.mounted) {
                                      setPageState(() => isSaving = false);
                                      ScaffoldMessenger.of(
                                        pageContext,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text('تعذر حفظ الحساب: $e'),
                                        ),
                                      );
                                    }
                                  }
                                },
                          icon: isSaving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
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
                                  ScaffoldMessenger.of(pageContext)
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
                              : () => Navigator.pop(pageContext, false),
                          icon: const Icon(Icons.close),
                          label: const Text('إلغاء'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    codeController.dispose();
    nameController.dispose();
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
                          style: TextStyle(color: Colors.blueGrey.shade700),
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
