import 'package:material_ui/material_ui.dart';
import 'theme/app_colors.dart';
import '../modules/dashboard/dashboard_screen.dart';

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
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          primary: AppColors.primary,
        ),
      ),
      home: const DashboardScreen(),
    );
  }
}
