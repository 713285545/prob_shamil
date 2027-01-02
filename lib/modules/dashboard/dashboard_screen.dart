import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import 'widgets/dashboard_cards.dart';
import 'widgets/dashboard_quick_actions.dart';
import 'widgets/dashboard_header.dart';
import 'widgets/dashboard_accounts_header.dart';
import 'widgets/dashboard_accounts_grid.dart';
import '../accounts/account_management_screen.dart';
import '../invoices/invoice_creation_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final List<MainAccount> accounts = const [
    MainAccount('الحسابات الشخصية', Icons.person_outline, '0.00', true),
    MainAccount('العملاء', Icons.groups_outlined, '0.00', true),
    MainAccount('الموردون', Icons.local_shipping_outlined, '0.00', false),
    MainAccount(
      'الصناديق والبنوك',
      Icons.account_balance_outlined,
      '0.00',
      true,
    ),
    MainAccount('المبيعات', Icons.point_of_sale_outlined, '0.00', true),
    MainAccount('المشتريات', Icons.shopping_cart_outlined, '0.00', false),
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

  Future<void> _handleQuickAction(String title) async {
    if (title != 'فاتورة جديدة') {
      showMessage('سيتم ربط $title بوظيفته الأصلية');
      return;
    }

    final invoiceId = await Navigator.of(context).push<int>(
      MaterialPageRoute<int>(
        builder: (_) => InvoiceCreationScreen(
          databaseProvider: () => AccountsDatabase.instance.database,
        ),
      ),
    );

    if (!mounted || invoiceId == null) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              DashboardHeader(
                onRefresh: refreshDashboard,
                onSettings: () => showMessage('الإعدادات ستُنفذ في مرحلتها'),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DashboardQuickActions(onAction: _handleQuickAction),
                      const SizedBox(height: 18),
                      DashboardAccountsHeader(onRefresh: refreshDashboard),
                      const SizedBox(height: 12),
                      DashboardAccountsGrid(
                        accounts: accounts,
                        onAccountTap: (account) => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const AccountManagementScreen(),
                          ),
                        ),
                      ),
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
            SummaryCell(
              title: 'إجمالي المدين (عليهم)',
              value: '0.00',
              color: AppColors.danger,
            ),
            SummaryCell(
              title: 'إجمالي الدائن (لهم)',
              value: '0.00',
              color: AppColors.success,
            ),
            SummaryCell(
              title: 'الصافي العام',
              value: '0.00',
              color: AppColors.primary,
            ),
            SummaryCell(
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
