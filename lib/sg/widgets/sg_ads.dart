import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../../core/network/api_endpoints.dart';
import '../data/sg_app_layout.dart';
import '../i18n/sg_i18n.dart';
import '../theme/sg_theme.dart';

/// Which ad placement a page is. `null` = no ads there.
String? sgAdPlacementFor(String path) => const {
      '/tours': 'tour',
      '/hotels': 'hotel',
      '/apartments': 'space',
      '/boats': 'boat',
      '/cars': 'car',
      '/events': 'event',
      '/flights': 'flight',
      '/museums': 'museum',
      '/guides': 'guide',
      '/store': 'product',
      '/visa': 'visa',
    }[path];

const _tabs = {'/home', '/discover', '/reservations', '/cart', '/profile'};

/// Opens a dashboard link: an app page (`/hotels`, `/tour/12`) or a website.
void sgOpenLink(BuildContext context, String? link) {
  if (link == null || link.isEmpty) return;
  if (link.startsWith('http')) {
    launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
    return;
  }
  final router = GoRouter.of(context);
  if (_tabs.contains(Uri.parse(link).path)) {
    router.go(link);
  } else {
    router.push(link);
  }
}

/// Counts views per user on this device and per page, so the dashboard's
/// "how often" setting holds on each page the ad is placed on (an ad on Home
/// and Hotels set to "once" shows once on Home and once on Hotels).
/// A new `rev` (admin: "show it again") resets it.
class _AdViews {
  // Per server too: test and live servers can both have an ad #1.
  static String _key(SgAd a, String placement) =>
      'sg_ad_${Uri.parse(ApiEndpoints.baseUrlB).host}_${a.key}_${a.rev}_$placement';
  static String get _today => DateTime.now().toIso8601String().substring(0, 10);

  static bool allowed(SgAd a, String placement, SharedPreferences p) {
    final key = _key(a, placement);
    final total = p.getInt(key) ?? 0;
    switch (a.frequency) {
      case 'every_open':
        return true;
      case 'limit':
        return total < a.maxTimes;
      case 'daily':
        final d = (p.getString('${key}_d') ?? '').split('|');
        final today = d.length == 2 && d[0] == _today ? int.tryParse(d[1]) ?? 0 : 0;
        return today < a.maxTimes;
      default: // once
        return total < 1;
    }
  }

  static Future<void> count(SgAd a, String placement, SharedPreferences p) async {
    final key = _key(a, placement);
    await p.setInt(key, (p.getInt(key) ?? 0) + 1);
    final d = (p.getString('${key}_d') ?? '').split('|');
    final today = d.length == 2 && d[0] == _today ? int.tryParse(d[1]) ?? 0 : 0;
    await p.setString('${key}_d', '$_today|${today + 1}');
  }
}

bool _showing = false;

/// Shows the first ad for [placement] that this user may still see.
/// Waits for the ad's image or video to load, and gives up quietly on errors
/// or if the user has already left the page.
///
/// Returns true when settled (shown, or nothing to show); false when it gave
/// up (left the page, network error), so the caller can try again later.
Future<bool> sgMaybeShowAd(BuildContext context, WidgetRef ref, String placement, {required bool Function() stillHere}) async {
  if (_showing) return false;
  try {
    final ads = await ref.read(sgAdsProvider.future).timeout(const Duration(seconds: 8));
    final prefs = await SharedPreferences.getInstance();
    final ad = ads.where((a) => a.placements.contains(placement) && _AdViews.allowed(a, placement, prefs)).firstOrNull;
    if (ad == null) return true;
    if (_showing || !context.mounted) return false;
    _showing = true;

    VideoPlayerController? video;
    Size? imageSize;
    if (ad.isVideo) {
      video = VideoPlayerController.networkUrl(Uri.parse(ad.url));
      await video.initialize().timeout(const Duration(seconds: 12));
      await video.setLooping(true);
      await video.setVolume(0);
    } else {
      imageSize = await _loadImage(CachedNetworkImageProvider(ad.url)).timeout(const Duration(seconds: 10));
    }
    if (!context.mounted || !stillHere()) {
      await video?.dispose();
      return false;
    }
    await _AdViews.count(ad, placement, prefs);
    if (!context.mounted) return false;
    await showGeneralDialog(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, __, ___) => _SgAdView(ad: ad, video: video, imageSize: imageSize, onLink: () => sgOpenLink(context, ad.link)),
      transitionBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    );
    await video?.dispose();
    return true;
  } catch (_) {
    // No ad is better than a broken one.
    return false;
  } finally {
    _showing = false;
  }
}

Future<Size> _loadImage(ImageProvider provider) {
  final done = Completer<Size>();
  final stream = provider.resolve(ImageConfiguration.empty);
  late final ImageStreamListener l;
  l = ImageStreamListener((info, _) {
    if (!done.isCompleted) done.complete(Size(info.image.width.toDouble(), info.image.height.toDouble()));
    stream.removeListener(l);
  }, onError: (e, s) {
    if (!done.isCompleted) done.completeError(e, s);
    stream.removeListener(l);
  });
  stream.addListener(l);
  return done.future;
}

class _SgAdView extends StatefulWidget {
  final SgAd ad;
  final VideoPlayerController? video;
  final Size? imageSize;
  final VoidCallback onLink;
  const _SgAdView({required this.ad, this.video, this.imageSize, required this.onLink});
  @override
  State<_SgAdView> createState() => _SgAdViewState();
}

class _SgAdViewState extends State<_SgAdView> {
  late int wait = widget.ad.closeAfter;
  Timer? timer;
  bool muted = true;

  @override
  void initState() {
    super.initState();
    widget.video?.play();
    if (wait > 0) {
      timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        setState(() => wait--);
        if (wait <= 0) t.cancel();
      });
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void _close() => Navigator.of(context).pop();

  void _open() {
    _close();
    widget.onLink();
  }

  Widget _media() {
    final v = widget.video;
    if (v != null) {
      return Center(child: AspectRatio(aspectRatio: v.value.aspectRatio, child: VideoPlayer(v)));
    }
    // Ads are usually posters with text: never crop them. The whole image is
    // shown, and a blurred copy of it fills the rest of the screen.
    final image = CachedNetworkImageProvider(widget.ad.url);
    return Stack(fit: StackFit.expand, children: [
      ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28, tileMode: TileMode.decal),
        child: Image(image: image, fit: BoxFit.cover),
      ),
      const ColoredBox(color: Color(0x66000000)),
      Image(image: image, fit: BoxFit.contain),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final ad = widget.ad;
    final hasLink = (ad.link ?? '').isNotEmpty;
    final cta = ad.cta;
    return PopScope(
      canPop: wait <= 0,
      child: Material(
        color: Colors.black,
        child: Stack(fit: StackFit.expand, children: [
          GestureDetector(onTap: hasLink && cta == null ? _open : null, child: _media()),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              child: Column(children: [
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(999)),
                    child: Text(tr('إعلان'), style: SG.body(12, weight: FontWeight.w700, color: Colors.white, height: 1.2)),
                  ),
                  const Spacer(),
                  if (widget.video != null) ...[
                    _RoundButton(
                      icon: muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                      label: muted ? tr('تشغيل الصوت') : tr('كتم الصوت'),
                      onTap: () {
                        setState(() => muted = !muted);
                        widget.video!.setVolume(muted ? 0 : 1);
                      },
                    ),
                    const SizedBox(width: 10),
                  ],
                  wait > 0
                      ? Container(
                          width: 44,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                          child: Text('$wait', style: SG.body(16, weight: FontWeight.w800, color: Colors.white, height: 1)),
                        )
                      : _RoundButton(icon: Icons.close_rounded, label: tr('إغلاق'), onTap: _close),
                ]),
                const Spacer(),
                if (hasLink && cta != null)
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: SG.purple,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      ),
                      onPressed: _open,
                      child: Text(cta, style: SG.body(16, weight: FontWeight.w800, color: Colors.white)),
                    ),
                  ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _RoundButton({required this.icon, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: Material(
          color: Colors.black54,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 44, height: 44, child: Icon(icon, color: Colors.white, size: 24)),
          ),
        ),
      );
}

extension on Iterable<SgAd> {
  SgAd? get firstOrNull => isEmpty ? null : first;
}
