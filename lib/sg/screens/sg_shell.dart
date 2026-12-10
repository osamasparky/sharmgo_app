import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/sg_api.dart';
import '../sg_router.dart';
import '../data/sg_guest_cart.dart';
import '../widgets/sg_ads.dart';
import '../widgets/sg_booking.dart';

import '../theme/sg_theme.dart';
import '../i18n/sg_i18n.dart';

class _Tab {
  final String path, label;
  final IconData icon, activeIcon;
  const _Tab(this.path, this.label, this.icon, this.activeIcon);
}

List<_Tab> get _tabs => [
      _Tab('/home', tr('الرئيسية'), Icons.home_outlined, Icons.home_rounded),
      _Tab('/discover', tr('استكشف'), Icons.explore_outlined, Icons.explore_rounded),
      _Tab('/reservations', tr('حجوزاتي'), Icons.confirmation_number_outlined, Icons.confirmation_number_rounded),
      _Tab('/cart', tr('السلة'), Icons.shopping_bag_outlined, Icons.shopping_bag_rounded),
      _Tab('/profile', tr('حسابي'), Icons.person_outline_rounded, Icons.person_rounded),
    ];

/// Pages without the bottom menu: one service/product/guide, the booking
/// flow, the scanner and forms. Everything else (tabs, lists, landings,
/// stores) keeps it.
final _noNav = RegExp(r'^/s/[^/]+/[^/]+$'
    r'|^/(tour|experience|hotel|apartment|boat|car|event|museum|product|guide)/[^/]+$'
    r'|^/(book|booking|booking-success)/'
    r'|^/(payment|edit-profile|provider/scan)$');

/// AppTabBar — 5 tabs, active = purple icon on a 56×30 purple-soft pill.
/// Also shows the dashboard's full-screen ads: once per launch on Home, and
/// when a service list opens.
class SgShell extends ConsumerStatefulWidget {
  final Widget child;
  const SgShell({super.key, required this.child});
  @override
  ConsumerState<SgShell> createState() => _SgShellState();
}

// Once per app run. Set only when the ad really showed (or there was none):
// a cold start can pass through /home on its way to the login page.
bool _appOpenAdDone = false;
bool _appOpenAdTrying = false;

class _SgShellState extends ConsumerState<SgShell> {
  String? _lastLoc;

  void _maybeAd(String loc) {
    if (loc == _lastLoc) return;
    _lastLoc = loc;
    final appOpen = loc == '/home' && !_appOpenAdDone && !_appOpenAdTrying;
    final placement = appOpen ? 'app_open' : sgAdPlacementFor(loc);
    if (placement == null) return;
    if (appOpen) _appOpenAdTrying = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) {
        _appOpenAdTrying = false;
        return;
      }
      final settled = await sgMaybeShowAd(context, ref, placement, stillHere: () => mounted && _lastLoc == loc);
      if (appOpen) {
        _appOpenAdTrying = false;
        if (settled) _appOpenAdDone = true;
      }
    });
  }

  @override
  void initState() {
    super.initState();
    // Signed in with guest items left from last time.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(sgIsAuthed)) sgSyncGuestCart(context, ref);
    });
  }

  @override
  Widget build(BuildContext context) {
    // Guest → signed in: move the guest cart into the account.
    ref.listen<bool>(sgIsAuthed, (was, now) {
      if (now && was == false) sgSyncGuestCart(context, ref);
    });
    final child = widget.child;
    final loc = GoRouterState.of(context).uri.path;
    _maybeAd(loc);
    final index = _tabs.indexWhere((t) => loc.startsWith(t.path));
    final cartCount = ref.watch(sgCartBadgeProvider);
    // Android (predictive back) only asks the root navigator, which can't see
    // this shell's pages and would close the app. So the shell takes Back
    // everywhere except Home: pop the page, or from another tab go Home.
    final atHome = loc == '/home';
    return PopScope(
      canPop: atHome,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final nav = sgShellNavigatorKey.currentState;
        if (nav != null && nav.canPop()) {
          nav.maybePop();
        } else {
          context.go('/home');
        }
      },
      child: Scaffold(
        body: child,
        bottomNavigationBar: _noNav.hasMatch(loc)
            ? null
            : Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: SG.line2)),
                ),
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    height: 64,
                    child: Row(children: [
                      for (var i = 0; i < _tabs.length; i++)
                        Expanded(
                          child: Semantics(
                            selected: i == index,
                            button: true,
                            label: _tabs[i].label,
                            child: InkWell(
                              onTap: () => context.go(_tabs[i].path),
                              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  width: 56,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: i == index ? SG.purpleSoft : Colors.transparent,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Badge(
                                    isLabelVisible: _tabs[i].path == '/cart' && cartCount > 0,
                                    label: Text('$cartCount'),
                                    backgroundColor: SG.danger,
                                    child: Icon(i == index ? _tabs[i].activeIcon : _tabs[i].icon,
                                        size: 22, color: i == index ? SG.purple : SG.muted),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(_tabs[i].label,
                                    style: SG.body(11,
                                        weight: i == index ? FontWeight.w700 : FontWeight.w600,
                                        color: i == index ? SG.purple : SG.muted,
                                        height: 1.1)),
                              ]),
                            ),
                          ),
                        ),
                    ]),
                  ),
                ),
              ),
      ),
    );
  }
}
