import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_colors.dart';

class DashboardQuickActions extends StatelessWidget {
  const DashboardQuickActions({
    super.key,
    required this.onAction,
  });

  final ValueChanged<String> onAction;

  static const List<String> actions = [
    'سند جديد',
    'حوالة جديدة',
    'كشف حساب',
    'قيود يومية',
    'الحركة اليومية',
    'الصناديق النقدية',
    'فاتورة جديدة',
    'صرف عملات',
    'البحث السريع',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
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
            runSpacing: 8,
            children: List.generate(actions.length, (index) {
              final isOrange = index % 3 == 1;

              return SizedBox(
                width: buttonWidth,
                height: 38,
                child: Material(
                  color: isOrange ? AppColors.accent : AppColors.primary,
                  borderRadius: BorderRadius.circular(7),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(7),
                    onTap: () => onAction(actions[index]),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            actions[index],
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.normal,
                            ),
                          ),
                        ),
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
}
