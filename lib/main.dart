
import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const SmartAccountApp());
}

const Color primaryBlue = Color(0xFF1976D2);
const Color accentOrange = Color(0xFFF39200);
const Color pageBackground = Color(0xFFF4F6F9);
const Color dangerRed = Color(0xFFE53935);
const Color successGreen = Color(0xFF1EBD1E);

class SmartAccountApp extends StatelessWidget {
  const SmartAccountApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'المحاسب الذكي برو',
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Arial',
        scaffoldBackgroundColor: pageBackground,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryBlue,
          primary: primaryBlue,
        ),
      ),
      home: const DashboardScreen(),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int selectedTab = 0;

  final List<_QuickAction> actions = List.generate(
    9,
    (index) => _QuickAction(
      title: 'إجراء سريع ${index + 1}',
      icon: Icons.dashboard_outlined,
    ),
  );

  final List<_MainAccount> accounts = const [
    _MainAccount('الحسابات الشخصية', Icons.person_outline, '0.00', true),
    _MainAccount('العملاء', Icons.groups_outlined, '0.00', true),
    _MainAccount('الموردون', Icons.local_shipping_outlined, '0.00', false),
    _MainAccount('الصناديق والبنوك', Icons.account_balance_outlined, '0.00', true),
    _MainAccount('المبيعات', Icons.point_of_sale_outlined, '0.00', true),
    _MainAccount('المشتريات', Icons.shopping_cart_outlined, '0.00', false),
  ];

  void showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message, textAlign: TextAlign.center),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void refreshDashboard() {
    setState(() {});
    showMessage('تم تحديث عرض الشاشة');
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              _buildNavigation(),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildQuickActions(),
                      const SizedBox(height: 18),
                      _buildAccountsHeader(),
                      const SizedBox(height: 12),
                      _buildAccountsGrid(),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
              _buildSummaryFooter(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFE2E8F0)),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: primaryBlue.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.account_balance_wallet_outlined,
              color: primaryBlue,
              size: 28,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'المحاسب الذكي برو',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E293B),
                  ),
                ),
                SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.circle, color: successGreen, size: 8),
                    SizedBox(width: 5),
                    Text(
                      'النظام جاهز',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'تحديث',
            onPressed: refreshDashboard,
            icon: const Icon(Icons.refresh, color: primaryBlue),
          ),
          IconButton(
            tooltip: 'الإعدادات',
            onPressed: () => showMessage('الإعدادات ستُنفذ في مرحلتها'),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
    );
  }

  Widget _buildNavigation() {
    const items = [
      ('الرئيسية', Icons.home_outlined),
      ('الكاشير', Icons.point_of_sale_outlined),
      ('الحركة اليومية', Icons.calendar_month_outlined),
      ('العروض والطلبيات', Icons.assignment_outlined),
      ('حركة المخزن', Icons.inventory_2_outlined),
      ('الجرد', Icons.fact_check_outlined),
    ];

    return Container(
      height: 52,
      color: Colors.white,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 4),
        itemBuilder: (context, index) {
          final active = selectedTab == index;
          return InkWell(
            onTap: () {
              setState(() => selectedTab = index);
              if (index != 0) {
                showMessage('قسم ${items[index].$1} قيد التجهيز');
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: active ? primaryBlue : Colors.transparent,
                    width: 3,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    items[index].$2,
                    size: 18,
                    color: active ? primaryBlue : Colors.blueGrey,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    items[index].$1,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: active ? FontWeight.bold : FontWeight.w500,
                      color: active ? primaryBlue : Colors.blueGrey,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuickActions() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final buttonWidth = (constraints.maxWidth - 20) / 3;

          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: List.generate(9, (index) {
              final isOrange = index % 3 == 1;

              return SizedBox(
                width: buttonWidth,
                height: 54,
                child: Material(
                  color: isOrange ? accentOrange : primaryBlue,
                  borderRadius: BorderRadius.circular(9),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(9),
                    onTap: () => showMessage(
                      'سيتم ربط ${actions[index].title} بوظيفته الأصلية',
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            actions[index].icon,
                            color: Colors.white,
                            size: 19,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              actions[index].title,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          );
        },
      ),
    );
  }

  Widget _buildAccountsHeader() {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'الحسابات الرئيسية',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1E293B),
            ),
          ),
        ),
        OutlinedButton.icon(
          onPressed: refreshDashboard,
          icon: const Icon(Icons.refresh, size: 16),
          label: const Text('تحديث'),
          style: OutlinedButton.styleFrom(
            foregroundColor: primaryBlue,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            visualDensity: VisualDensity.compact,
          ),
        ),
      ],
    );
  }

  Widget _buildAccountsGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 4
            : constraints.maxWidth >= 600
                ? 3
                : 2;

        final itemWidth =
            (constraints.maxWidth - ((columns - 1) * 12)) / columns;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: accounts.map((account) {
            return SizedBox(
              width: itemWidth,
              child: _AccountCard(
                account: account,
                onTap: () => showMessage(
                  'سيتم فتح ${account.title} عند تنفيذ وحدة الحسابات',
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildSummaryFooter() {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 9, 8, 9),
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(
          top: BorderSide(color: Color(0xFFE2E8F0), width: 2),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.07),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _SummaryCell(
              title: 'إجمالي المدين (عليهم)',
              value: '0.00',
              color: dangerRed,
            ),
            _SummaryCell(
              title: 'إجمالي الدائن (لهم)',
              value: '0.00',
              color: successGreen,
            ),
            _SummaryCell(
              title: 'الصافي العام',
              value: '0.00',
              color: primaryBlue,
            ),
            _SummaryCell(
              title: 'عدد التصنيفات',
              value: '0',
              color: Colors.blueGrey,
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAction {
  final String title;
  final IconData icon;

  const _QuickAction({
    required this.title,
    required this.icon,
  });
}

class _MainAccount {
  final String title;
  final IconData icon;
  final String balance;
  final bool creditor;

  const _MainAccount(
    this.title,
    this.icon,
    this.balance,
    this.creditor,
  );
}

class _AccountCard extends StatelessWidget {
  final _MainAccount account;
  final VoidCallback onTap;

  const _AccountCard({
    required this.account,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 15,
          ),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFE2E8F0)),
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.035),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  account.icon,
                  color: primaryBlue,
                  size: 27,
                ),
              ),
              const SizedBox(height: 9),
              Text(
                account.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                account.balance,
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: account.creditor ? successGreen : dangerRed,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryCell extends StatelessWidget {
  final String title;
  final String value;
  final Color color;

  const _SummaryCell({
    required this.title,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 142,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              color: Color(0xFF64748B),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

