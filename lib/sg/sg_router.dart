import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/router/app_router.dart' show rootNavigatorKey;
import '../features/auth/forgot_password_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/auth/reset_password_screen.dart';
import '../features/profile/notifications_screen.dart';
import 'screens/account/sg_edit_profile_screen.dart';
import 'screens/account/sg_provider_screens.dart';
import 'screens/account/sg_profile_screen.dart';
import 'screens/account/sg_trips_screen.dart';
import 'screens/auth/sg_login_screen.dart';
import 'screens/auth/sg_splash_screen.dart';
import 'screens/booking/sg_cart_screen.dart';
import 'screens/booking/sg_payment_screen.dart';
import 'screens/booking/sg_ticket_screen.dart';
import 'screens/booking/sg_tour_checkout_screen.dart';
import 'screens/discover/sg_discover_screen.dart';
import 'screens/home/sg_home_screen.dart';
import 'screens/services/sg_detail_screens.dart';
import 'screens/services/sg_guides_shop_visa.dart';
import 'screens/services/sg_more_lists.dart';
import 'screens/services/sg_service_list_screen.dart';
import 'screens/services/sg_shop_screens.dart';
import 'screens/sg_shell.dart';
import 'theme/sg_theme.dart';
import 'widgets/sg_widgets.dart';
import 'i18n/sg_i18n.dart';

/// The in-app navigator (every page except splash and login). SgShell uses it
/// for the system Back button.
final sgShellNavigatorKey = GlobalKey<NavigatorState>();

GoRoute _detail(String path, String type) => GoRoute(
      path: path,
      builder: (_, s) => SgDetailRoute(type: type, id: int.tryParse(s.pathParameters['id'] ?? '') ?? 0),
    );

GoRoute _list(String path, String type) => GoRoute(
      path: path,
      builder: (_, s) {
        final cat = s.uri.queryParameters['cat'];
        final loc = s.uri.queryParameters['location'];
        return SgServiceListScreen(
          key: ValueKey(s.uri.toString()),
          type: type,
          initialParams: {
            if (cat != null) 'cat_id[]': int.tryParse(cat) ?? cat,
            if (loc != null) 'location_id': int.tryParse(loc) ?? loc,
          },
        );
      },
    );

final sgRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SgSplashScreen()),
      GoRoute(path: '/login', builder: (_, s) => SgLoginScreen(redirect: s.uri.queryParameters['redirect'])),
      GoRoute(path: '/register', builder: (_, __) => const RegisterScreen()),
      GoRoute(path: '/forgot-password', builder: (_, __) => const ForgotPasswordScreen()),
      GoRoute(
        path: '/reset-password',
        builder: (_, s) => ResetPasswordScreen(email: s.extra is String ? s.extra as String : (s.uri.queryParameters['email'] ?? '')),
      ),
      GoRoute(path: '/favorites', redirect: (_, __) => '/reservations?tab=fav'),
      // Every in-app page lives in one shell (one navigator, so any page can
      // push any other). SgShell hides the menu on detail pages and booking flows.
      ShellRoute(
        navigatorKey: sgShellNavigatorKey,
        builder: (_, __, child) => SgShell(child: child),
        routes: [
          GoRoute(path: '/home', pageBuilder: (_, __) => const NoTransitionPage(child: SgHomeScreen())),
          GoRoute(path: '/discover', pageBuilder: (_, __) => const NoTransitionPage(child: SgDiscoverScreen())),
          GoRoute(
            path: '/reservations',
            pageBuilder: (_, s) => NoTransitionPage(
              key: ValueKey(s.uri.toString()),
              child: SgTripsScreen(initialTab: s.uri.queryParameters['tab'] == 'fav' ? 3 : 0),
            ),
          ),
          GoRoute(path: '/cart', pageBuilder: (_, __) => const NoTransitionPage(child: SgCartScreen())),
          GoRoute(path: '/profile', pageBuilder: (_, __) => const NoTransitionPage(child: SgProfileScreen())),
          // Lists
          _list('/tours', 'tour'),
          _list('/hotels', 'hotel'),
          _list('/apartments', 'space'),
          _list('/boats', 'boat'),
          GoRoute(path: '/flights', builder: (_, __) => const SgFlightsScreen()),
          GoRoute(path: '/cars', builder: (_, __) => const SgCarsScreen()),
          GoRoute(path: '/events', builder: (_, __) => const SgEventsScreen()),
          GoRoute(path: '/museums', builder: (_, __) => const SgMuseumsScreen()),
          GoRoute(path: '/guides', builder: (_, __) => const SgGuidesScreen()),
          GoRoute(
              path: '/store',
              builder: (_, s) => SgShopScreen(key: ValueKey(s.uri.toString()), category: int.tryParse(s.uri.queryParameters['cat'] ?? ''))),
          GoRoute(path: '/store/:id', builder: (_, s) => SgStoreScreen(id: int.tryParse(s.pathParameters['id']!) ?? 0)),
          GoRoute(path: '/visa', builder: (_, __) => const SgVisaScreen()),
          GoRoute(path: '/search', builder: (_, s) => SgSearchScreen(type: s.uri.queryParameters['type'])),
          GoRoute(path: '/map', builder: (_, s) => SgMapScreen(type: s.uri.queryParameters['type'] ?? 'tour')),
          GoRoute(
            path: '/area/:id',
            builder: (_, s) => SgAreaScreen(id: int.tryParse(s.pathParameters['id']!) ?? 0, name: s.uri.queryParameters['name'] ?? ''),
          ),
          GoRoute(path: '/notifications', builder: (_, __) => const NotificationsScreen()),
          // Provider tools (vendors / guides / admins)
          GoRoute(path: '/provider', builder: (_, __) => const SgProviderHomeScreen()),
          GoRoute(
            path: '/provider/attendance',
            builder: (_, s) => SgAttendanceListScreen(
              type: s.uri.queryParameters['type'] ?? '',
              objectId: int.tryParse(s.uri.queryParameters['id'] ?? '') ?? 0,
              date: s.uri.queryParameters['date'] ?? '',
              title: s.uri.queryParameters['title'] ?? '',
            ),
          ),
          // Details, booking flows (the menu hides itself on these — see SgShell)
          GoRoute(
            path: '/s/:type/:id',
            builder: (_, s) => SgDetailRoute(type: s.pathParameters['type']!, id: int.tryParse(s.pathParameters['id'] ?? '') ?? 0),
          ),
          _detail('/tour/:id', 'tour'),
          _detail('/experience/:id', 'tour'),
          _detail('/hotel/:id', 'hotel'),
          _detail('/apartment/:id', 'space'),
          _detail('/boat/:id', 'boat'),
          _detail('/car/:id', 'car'),
          _detail('/event/:id', 'event'),
          _detail('/museum/:id', 'museum'),
          _detail('/product/:id', 'product'),
          GoRoute(path: '/guide/:id', builder: (_, s) => SgGuideProfileScreen(id: s.pathParameters['id']!)),
          GoRoute(path: '/provider/scan', builder: (_, __) => const SgScannerScreen()),
          // Booking
          GoRoute(path: '/book/tour/:id', builder: (_, s) => SgTourCheckoutScreen(id: int.tryParse(s.pathParameters['id']!) ?? 0)),
          GoRoute(path: '/payment', builder: (_, __) => const SgPaymentScreen()),
          GoRoute(path: '/booking-success/:code', builder: (_, s) => SgTicketScreen(code: s.pathParameters['code']!)),
          GoRoute(path: '/booking/:code', builder: (_, s) => SgBookingDetailScreen(code: s.pathParameters['code']!)),
          GoRoute(path: '/edit-profile', builder: (_, __) => const SgEditProfileScreen()),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: SafeArea(
        child: Column(children: [
          const SgTopBar(title: ''),
          Expanded(
            child: Center(
              child: SgEmpty(
                icon: Icons.explore_off_rounded,
                title: tr('الصفحة دي مش موجودة'),
                message: state.uri.path,
                action: tr('الرئيسية'),
                onAction: () => context.go('/home'),
              ),
            ),
          ),
        ]),
      ),
    ),
  );
});

/// Brand color for platform chrome.
const sgBrandColor = SG.purple;
