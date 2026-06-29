import 'dart:async';
import 'dart:html' as html;
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:go_router/go_router.dart';

import 'core/config.dart';
import 'core/app_theme.dart';

import 'features/auth/login_screen.dart';
import 'features/auth/signup_screen.dart';
import 'features/auth/otp_screen.dart';
import 'features/gallery/gallery_screen.dart';
import 'features/gallery/gallery_provider.dart';
import 'features/gallery/image_preview_screen.dart';
import 'features/store/store_screen.dart';
import 'features/ai/ai_generator_screen.dart';
import 'features/ai/ai_voice_screen.dart';
import 'features/request/request_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/admin/admin_screen.dart';
import 'features/credits/credits_screen.dart';
import 'features/subscriptions/subscription_screen.dart';
import 'features/profile/api_keys_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  String? oauthCallbackUrl;

  if (kIsWeb) {
    try {
      final uri = Uri.tryParse(html.window.location.href);
      if (uri != null && uri.queryParameters.containsKey('code')) {
        oauthCallbackUrl = uri.toString();
        html.window.history.replaceState(
          null,
          '',
          '${uri.origin}${uri.path}',
        );
      }
    } catch (e) {
      debugPrint('URL handling error: $e');
    }
  }

  try {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      anonKey: AppConfig.supabaseAnonKey,
    );
  } catch (e) {
    debugPrint('Supabase init error (app will run with limited features): $e');
  }

  if (kIsWeb && oauthCallbackUrl != null) {
    try {
      await Supabase.instance.client.auth
          .getSessionFromUrl(Uri.parse(oauthCallbackUrl));
    } catch (e) {
      debugPrint('PKCE exchange error: $e');
    }
  }

  runApp(const ProviderScope(child: AudopixApp()));
}

class GoRouterRefreshStream extends ChangeNotifier {
  late final StreamSubscription<dynamic> _subscription;

  GoRouterRefreshStream(Stream<dynamic> stream) {
    notifyListeners();
    _subscription = stream.asBroadcastStream().listen(
          (dynamic _) => notifyListeners(),
          onError: (Object _) {},
        );
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  Stream<dynamic> authStream;
  try {
    final client = Supabase.instance.client;
    authStream = client.auth.onAuthStateChange;
  } catch (_) {
    authStream = const Stream.empty();
  }

  return GoRouter(
    initialLocation: '/',
    refreshListenable: GoRouterRefreshStream(authStream),
    redirect: (context, state) {
      User? user;
      try {
        user = Supabase.instance.client.auth.currentUser;
      } catch (_) {}

      final isLoggingIn = state.matchedLocation == '/login' ||
                          state.matchedLocation == '/signup' ||
                          state.matchedLocation == '/otp';

      final isPublicRoute = state.matchedLocation == '/' ||
                           state.matchedLocation == '/store' ||
                           state.matchedLocation == '/preview';

      if (user == null) {
        return (isPublicRoute || isLoggingIn) ? null : '/login';
      }

      if (user.emailConfirmedAt == null && !isLoggingIn) {
        if (!isPublicRoute) return '/login';
      }

      if (isLoggingIn) {
        return '/';
      }

      return null;
    },
    routes: [
      ShellRoute(
        builder: (context, state, child) => ScaffoldWithNavBar(child: child),
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const GalleryScreen(),
          ),
          GoRoute(
            path: '/store',
            builder: (context, state) => const StoreScreen(),
          ),
          GoRoute(
            path: '/ai',
            builder: (context, state) => const AIGeneratorScreen(),
          ),
          GoRoute(
            path: '/voice',
            builder: (context, state) => const AIVoiceScreen(),
          ),
          GoRoute(
            path: '/request',
            builder: (context, state) => const RequestScreen(),
          ),
          GoRoute(
            path: '/profile',
            builder: (context, state) => const ProfileScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => LoginPage(
          message: state.uri.queryParameters['message'],
        ),
      ),
      GoRoute(
        path: '/signup',
        builder: (context, state) => const SignUpPage(),
      ),
      GoRoute(
        path: '/otp',
        builder: (context, state) => OTPScreen(email: state.extra as String),
      ),
      GoRoute(
        path: '/preview',
        parentNavigatorKey: null,
        builder: (context, state) => ImagePreviewScreen(image: state.extra as ImageModel),
      ),
      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminScreen(),
      ),
      GoRoute(
        path: '/credits',
        builder: (context, state) => const CreditsScreen(),
      ),
      GoRoute(
        path: '/subscription',
        builder: (context, state) => const SubscriptionScreen(),
      ),
      GoRoute(
        path: '/api-keys',
        builder: (context, state) => const ApiKeysScreen(),
      ),
    ],
  );
});

class AudopixApp extends ConsumerWidget {
  const AudopixApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Audopix',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      routerConfig: router,
    );
  }
}

class ScaffoldWithNavBar extends StatelessWidget {
  final Widget child;
  const ScaffoldWithNavBar({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).matchedLocation;

    int currentIndex = 0;
    if (location == '/') currentIndex = 0;
    if (location == '/store') currentIndex = 1;
    if (location == '/ai') currentIndex = 2;
    if (location == '/voice') currentIndex = 3;
    if (location == '/request') currentIndex = 4;
    if (location == '/profile') currentIndex = 5;

    return Scaffold(
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        switchInCurve: Curves.easeOutQuint,
        switchOutCurve: Curves.easeInQuint,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: child,
        ),
        child: KeyedSubtree(key: ValueKey(location), child: child),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.06))),
        ),
        child: NavigationBar(
          selectedIndex: currentIndex,
          onDestinationSelected: (index) {
            if (index == 0) context.go('/');
            if (index == 1) context.go('/store');
            if (index == 2) context.go('/ai');
            if (index == 3) context.go('/voice');
            if (index == 4) context.go('/request');
            if (index == 5) context.go('/profile');
          },
          backgroundColor: AppTheme.bgDark,
          indicatorColor: AppTheme.primaryPurple.withValues(alpha: 0.2),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return const TextStyle(color: AppTheme.primaryPurple, fontSize: 10, fontWeight: FontWeight.w600);
            }
            return const TextStyle(color: Colors.grey, fontSize: 10);
          }),
          height: 72,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.grid_view_rounded), label: 'Gallery'),
            NavigationDestination(icon: Icon(Icons.store_rounded), label: 'Store'),
            NavigationDestination(icon: Icon(Icons.auto_awesome_rounded), label: 'AI Magic'),
            NavigationDestination(icon: Icon(Icons.record_voice_over_rounded), label: 'AI Voice'),
            NavigationDestination(icon: Icon(Icons.add_task_rounded), label: 'Request'),
            NavigationDestination(icon: Icon(Icons.person_rounded), label: 'Dashboard'),
          ],
        ),
      ),
    );
  }
}
