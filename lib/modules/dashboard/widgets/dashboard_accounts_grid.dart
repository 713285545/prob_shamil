import 'package:material_ui/material_ui.dart';
import 'dashboard_cards.dart';

class DashboardAccountsGrid extends StatelessWidget {
  const DashboardAccountsGrid({
    super.key,
    required this.accounts,
    required this.onAccountTap,
  });

  final List<MainAccount> accounts;
  final ValueChanged<MainAccount> onAccountTap;

  @override
  Widget build(BuildContext context) {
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
              child: AccountCard(
                account: account,
                onTap: () => onAccountTap(account),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

