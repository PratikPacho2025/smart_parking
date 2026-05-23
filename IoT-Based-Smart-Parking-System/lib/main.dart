import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'core/state/app_controller.dart';
import 'core/theme/app_theme.dart';
import 'firebase_options.dart';
import 'features/auth/auth_screen.dart';
import 'features/dashboard/home_dashboard_screen.dart';
import 'features/prediction/prediction_screen.dart';
import 'features/splash/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  Object? firebaseInitError;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (error) {
    firebaseInitError = error;
  }

  runApp(SmartParkingApp(firebaseInitError: firebaseInitError));
}

class SmartParkingApp extends StatefulWidget {
  const SmartParkingApp({super.key, this.firebaseInitError});

  final Object? firebaseInitError;

  @override
  State<SmartParkingApp> createState() => _SmartParkingAppState();
}

class _SmartParkingAppState extends State<SmartParkingApp> {
  @override
  void dispose() {
    appController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.firebaseInitError != null) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        home: _FirebaseSetupErrorScreen(error: widget.firebaseInitError!),
      );
    }

    return ValueListenableBuilder<ThemeMode>(
      valueListenable: appController.themeMode,
      builder: (context, mode, _) {
        return MaterialApp(
          title: 'Smart Parking',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: mode,
          initialRoute: SplashScreen.route,
          onGenerateRoute: _onGenerateRoute,
          onUnknownRoute: (settings) => _buildAnimatedRoute(
            settings,
            const SplashScreen(),
          ),
        );
      },
    );
  }

  Route<dynamic> _onGenerateRoute(RouteSettings settings) {
    final page = switch (settings.name) {
      SplashScreen.route => const SplashScreen(),
      AuthScreen.route => const AuthScreen(),
      HomeDashboardScreen.route => const HomeDashboardScreen(),
      PredictionScreen.route => const PredictionScreen(),
      _ => const SplashScreen(),
    };

    return _buildAnimatedRoute(settings, page);
  }

  Route<dynamic> _buildAnimatedRoute(RouteSettings settings, Widget page) {
    return PageRouteBuilder<void>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final fade = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        final slide = Tween<Offset>(
          begin: const Offset(0.04, 0),
          end: Offset.zero,
        ).animate(
          CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          ),
        );

        return FadeTransition(
          opacity: fade,
          child: SlideTransition(
            position: slide,
            child: child,
          ),
        );
      },
    );
  }
}

class _FirebaseSetupErrorScreen extends StatelessWidget {
  const _FirebaseSetupErrorScreen({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Firebase setup error',
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 16),
                Text(
                  'Firebase could not initialize for this platform or configuration.',
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 12),
                SelectableText(error.toString()),
                const SizedBox(height: 16),
                const Text(
                  'This project currently has Firebase options for Android and web only. If you are running Windows desktop, you need a Windows Firebase configuration generated for this app.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
