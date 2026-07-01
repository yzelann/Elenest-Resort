import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/router/app_router.dart';
import 'core/config/supabase_config.dart';
import 'core/theme/app_theme.dart';
import 'models/user_role.dart';
import 'screens/landing_page.dart';
import 'services/api_service.dart';
import 'services/auth_service.dart';
import 'services/supabase_service.dart';
import 'utils/constants.dart';
import 'widgets/resort_logo.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
    );
  }

  try {
    await SupabaseService.initialize();
    AuthService.instance.initializeOAuthListener();
  } catch (error, stackTrace) {
    debugPrint('Supabase init failed: $error');
    debugPrint('$stackTrace');
  }

  runApp(const ElenestResortApp());
}

class ElenestResortApp extends StatelessWidget {
  const ElenestResortApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      navigatorKey: AuthService.instance.navigatorKey,
      onGenerateRoute: AppRouter.onGenerateRoute,
      scrollBehavior: const MaterialScrollBehavior().copyWith(scrollbars: kIsWeb),
      home: const AppBootstrap(),
    );
  }
}

/// Splash then session restore or landing page.
class AppBootstrap extends StatefulWidget {
  const AppBootstrap({super.key});

  @override
  State<AppBootstrap> createState() => _AppBootstrapState();
}

class _AppBootstrapState extends State<AppBootstrap> {
  String? _initError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _boot());
  }

  Future<void> _boot() async {
    if (!SupabaseService.isReady) {
      if (mounted) setState(() => _initError = 'Could not connect to Supabase.');
      return;
    }

    await Future.delayed(const Duration(milliseconds: 600));

    var hasSession = false;
    try {
      hasSession = await AuthService.instance.loadSession().timeout(
        const Duration(seconds: 5),
        onTimeout: () => false,
      );
    } catch (_) {
      await ApiService.instance.logout();
    }

    if (!mounted) return;

    final role = AuthService.instance.currentRole;
    final target = hasSession && role != null
        ? role.homeRoute
        : AppRoleRoutes.landing;

    _navigateTo(target);
  }

  void _navigateTo(String routeName) {
    void push() {
      final nav = AuthService.instance.navigatorKey.currentState;
      if (nav == null) return;

      nav.pushNamedAndRemoveUntil(routeName, (route) => false);
    }

    // Ensure navigator is attached (required when using navigatorKey on web).
    if (AuthService.instance.navigatorKey.currentState != null) {
      push();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (AuthService.instance.navigatorKey.currentState != null) {
          push();
        } else {
          // Last-resort direct replacement if named routes fail.
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const LandingPage()),
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_initError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.cloud_off, size: 48, color: AppColors.pink),
                const SizedBox(height: 16),
                Text(
                  _initError!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  SupabaseConfig.projectUrl,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.pink, Color(0xFFB8325E), AppColors.dark],
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const ResortLogo(height: 64, tintWhite: true),
            const SizedBox(height: 16),
            Text(
              AppStrings.appName,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                  ),
            ),
            const SizedBox(height: 24),
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
