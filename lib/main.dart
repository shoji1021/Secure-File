import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'utils/app_theme.dart';
import 'providers/vault_provider.dart';
import 'services/storage_service.dart';
import 'services/transfer_service.dart';
import 'screens/calculator_screen.dart';
import 'screens/vault_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // システムUIをダーク設定
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: AppTheme.black,
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  // 縦画面固定
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // ストレージ初期化
  await StorageService.instance.initialize();
  await TransferService.instance.initialize();

  runApp(const CalcVaultApp());
}

class CalcVaultApp extends StatelessWidget {
  const CalcVaultApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => VaultProvider()..initialize(),
      child: MaterialApp(
        title: 'Calculator',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: const AppRoot(),
      ),
    );
  }
}

class AppRoot extends StatelessWidget {
  const AppRoot({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<VaultProvider>(
      builder: (context, provider, _) {
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          transitionBuilder: (child, animation) {
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: provider.appState == AppState.vault
                      ? const Offset(0, 0.05)
                      : const Offset(0, -0.05),
                  end: Offset.zero,
                ).animate(CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutCubic,
                )),
                child: child,
              ),
            );
          },
          child: provider.appState == AppState.vault
              ? const VaultScreen(key: ValueKey('vault'))
              : const CalculatorScreen(key: ValueKey('calculator')),
        );
      },
    );
  }
}
