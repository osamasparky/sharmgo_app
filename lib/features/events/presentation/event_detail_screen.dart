import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/utils/share_helper.dart';
import '../../../core/widgets/image_viewer_dialog.dart';
import '../../../core/widgets/saudi_riyal_symbol.dart';
import '../../wishlist/data/wishlist_repository.dart';
import '../data/event_repository.dart';
import '../../auth/auth_provider.dart';
import '../../booking/data/booking_repository.dart';
import '../../cart/data/cart_repository.dart';

class EventDetailScreen extends ConsumerStatefulWidget {
  final dynamic eventId;

  const EventDetailScreen({super.key, required this.eventId});

  @override
  ConsumerState<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends ConsumerState<EventDetailScreen> {
  int _currentGalleryIndex = 0;

  Future<void> _openMap(EventItemModel event) async {
    final lat = event.mapLat ?? 24.7136;
    final lng = event.mapLng ?? 46.6753;
    final url =
        Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final eventAsync = ref.watch(eventDetailProvider(widget.eventId));
    final isAuthenticated = ref.watch(authProvider).isAuthenticated;
    final currentLocale = ref.watch(localeProvider);
    final isAr = currentLocale.languageCode == 'ar';
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final cardBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final surfaceBg =
        isDark ? const Color(0xFF161220) : const Color(0xFFFAF7FC);

    return Scaffold(
      backgroundColor: bg,
      body: eventAsync.when(
        data: (event) {
          final images =
              event.gallery.isNotEmpty ? event.gallery : [event.imageUrl];

          return Stack(
            children: [
              CustomScrollView(
                slivers: [
                  SliverAppBar(
                    expandedHeight: 340,
                    pinned: true,
                    backgroundColor: bg,
                    leading: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: CircleAvatar(
                        backgroundColor: Colors.black.withValues(alpha: 0.55),
                        child: IconButton(
                          icon: Icon(
                            isAr ? Icons.arrow_back_ios_new_rounded : Icons.arrow_back_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                          onPressed: () {
                            if (Navigator.of(context).canPop()) {
                              Navigator.of(context).pop();
                            } else if (context.canPop()) {
                              context.pop();
                            } else {
                              context.go('/home');
                            }
                          },
                        ),
                      ),
                    ),
                    actions: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4.0, vertical: 8.0),
                        child: CircleAvatar(
                          backgroundColor: Colors.black.withValues(alpha: 0.55),
                          child: IconButton(
                            icon: Icon(
                              ref
                                      .watch(wishlistProvider)
                                      .isFavorite(widget.eventId, 'event')
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                              color: ref
                                      .watch(wishlistProvider)
                                      .isFavorite(widget.eventId, 'event')
                                  ? AppColors.error
                                  : AppColors.accentGold,
                            ),
                            onPressed: () async {
                              final added = await ref
                                  .read(wishlistProvider.notifier)
                                  .toggleFavorite(
                                    WishlistItemModel(
                                      id: int.tryParse(
                                              widget.eventId.toString()) ??
                                          0,
                                      objectId: int.tryParse(
                                              widget.eventId.toString()) ??
                                          0,
                                      objectModel: 'event',
                                      title: event.title,
                                      imageUrl: event.imageUrl,
                                      price: event.priceNum,
                                      location: event.location,
                                    ),
                                  );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      added
                                          ? (isAr
                                              ? 'تمت إضافة الفعالية إلى المفضلة ❤️'
                                              : 'Added event to favorites ❤️')
                                          : (isAr
                                              ? 'تمت إزالة الفعالية من المفضلة'
                                              : 'Removed from favorites'),
                                      style: GoogleFonts.cairo(),
                                    ),
                                    backgroundColor:
                                        added ? AppColors.primaryMauve : cardBg,
                                    behavior: SnackBarBehavior.floating,
                                    duration: const Duration(seconds: 2),
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4.0, vertical: 8.0),
                        child: CircleAvatar(
                          backgroundColor: Colors.black.withValues(alpha: 0.55),
                          child: IconButton(
                            icon: const Icon(Icons.share_outlined,
                                color: Colors.white),
                            onPressed: () => ShareHelper.shareItem(
                              context: context,
                              title: event.title,
                              category:
                                  isAr ? 'فعالية وتجربة' : 'Event & Experience',
                              id: widget.eventId.toString(),
                              price: event.price,
                              location: event.location,
                              type: 'event',
                            ),
                          ),
                        ),
                      ),
                    ],
                    flexibleSpace: FlexibleSpaceBar(
                      background: Stack(
                        fit: StackFit.expand,
                        children: [
                          PageView.builder(
                            itemCount: images.length,
                            onPageChanged: (idx) =>
                                setState(() => _currentGalleryIndex = idx),
                            itemBuilder: (context, index) {
                              return GestureDetector(
                                onTap: () => ImageViewerDialog.show(context,
                                    images: images, initialIndex: index),
                                child: CachedNetworkImage(
                                  imageUrl: images[index],
                                  fit: BoxFit.cover,
                                  errorWidget: (_, __, ___) => Container(
                                    color: surfaceBg,
                                    child: const Icon(Icons.festival_outlined,
                                        color: AppColors.accentGold, size: 80),
                                  ),
                                ),
                              );
                            },
                          ),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.5),
                                  Colors.transparent,
                                  bg.withValues(alpha: 0.8),
                                  bg,
                                ],
                                stops: const [0.0, 0.4, 0.85, 1.0],
                              ),
                            ),
                          ),
                          if (images.length > 1)
                            Positioned(
                              bottom: 16,
                              left: isAr ? 16 : null,
                              right: isAr ? null : 16,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.white24),
                                ),
                                child: Text(
                                  '📸 ${_currentGalleryIndex + 1} / ${images.length}',
                                  style: GoogleFonts.cairo(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 130),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryMauve
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: AppColors.primaryMauve
                                        .withValues(alpha: 0.3),
                                  ),
                                ),
                                child: Text(
                                  isAr
                                      ? 'فعالية وموسم سعودي'
                                      : 'Saudi Event & Season',
                                  style: GoogleFonts.cairo(
                                    color: AppColors.primaryMauve,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  const Icon(Icons.star_rounded,
                                      color: AppColors.accentGold, size: 20),
                                  const SizedBox(width: 4),
                                  Text(
                                    isAr ? '4.9 (مميز)' : '4.9 (Featured)',
                                    style: GoogleFonts.cairo(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            event.title,
                            style: GoogleFonts.cairo(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(Icons.location_on_outlined,
                                  color: AppColors.accentGold, size: 18),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  event.location,
                                  style: GoogleFonts.cairo(
                                    fontSize: 13,
                                    color: textSub,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // Quick Info Box
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: cardBorder),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _buildInfo(
                                  icon: Icons.calendar_today_outlined,
                                  title: isAr ? 'التاريخ' : 'Date',
                                  value: event.date,
                                  textPrimary: textPrimary,
                                  textSub: textSub,
                                ),
                                Container(
                                  width: 1,
                                  height: 32,
                                  color: cardBorder,
                                ),
                                _buildInfo(
                                  icon: Icons.schedule_outlined,
                                  title: isAr ? 'المدة' : 'Duration',
                                  value: event.duration,
                                  textPrimary: textPrimary,
                                  textSub: textSub,
                                ),
                                Container(
                                  width: 1,
                                  height: 32,
                                  color: cardBorder,
                                ),
                                _buildInfo(
                                  icon: Icons.access_time_rounded,
                                  title: isAr ? 'وقت البدء' : 'Start Time',
                                  value: event.startTime ??
                                      (isAr ? '٥:٠٠ م' : '5:00 PM'),
                                  textPrimary: textPrimary,
                                  textSub: textSub,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),

                          // Description
                          Text(
                            isAr ? 'عن الفعالية' : 'About Event',
                            style: GoogleFonts.cairo(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            event.description,
                            style: GoogleFonts.cairo(
                              fontSize: 14,
                              height: 1.7,
                              color: textSub,
                            ),
                          ),
                          const SizedBox(height: 24),

                          // Ticket Types Available
                          if (event.ticketTypes.isNotEmpty) ...[
                            Text(
                              isAr
                                  ? 'فئات التذاكر المتاحة'
                                  : 'Available Ticket Categories',
                              style: GoogleFonts.cairo(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: textPrimary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ...event.ticketTypes.map((t) => Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: cardBg,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: cardBorder),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.confirmation_number_outlined,
                                            color: AppColors.accentGold,
                                            size: 20,
                                          ),
                                          const SizedBox(width: 10),
                                          Text(
                                            t.getDisplayName(isAr),
                                            style: GoogleFonts.cairo(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                              color: textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                      CurrencyText(
                                        '${t.price.toStringAsFixed(0)} ﷼',
                                        style: GoogleFonts.cairo(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: AppColors.accentGold,
                                        ),
                                      ),
                                    ],
                                  ),
                                )),
                            const SizedBox(height: 20),
                          ],

                          // Interactive Google Map Section
                          Text(
                            isAr
                                ? 'الموقع الجغرافي والوصول'
                                : 'Location & Directions',
                            style: GoogleFonts.cairo(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          GestureDetector(
                            onTap: () => _openMap(event),
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: AppColors.accentGold
                                      .withValues(alpha: 0.4),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                        alpha: isDark ? 0.25 : 0.04),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppColors.accentGold
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: const Icon(
                                      Icons.directions_outlined,
                                      color: AppColors.accentGold,
                                      size: 26,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          event.location,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.cairo(
                                            color: textPrimary,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          isAr
                                              ? 'انقر لفتح الاتجاهات المباشرة عبر خرائط Google'
                                              : 'Tap to open directions in Google Maps',
                                          style: GoogleFonts.cairo(
                                            color: AppColors.accentGold,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.open_in_new,
                                      color: AppColors.accentGold, size: 18),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 30)),
                ],
              ),

              // Bottom Sticky Booking Bar
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    14,
                    20,
                    MediaQuery.of(context).padding.bottom + 12,
                  ),
                  decoration: BoxDecoration(
                    color: cardBg,
                    border: Border(top: BorderSide(color: cardBorder)),
                    boxShadow: [
                      BoxShadow(
                        color:
                            Colors.black.withValues(alpha: isDark ? 0.3 : 0.06),
                        blurRadius: 10,
                        offset: const Offset(0, -4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            isAr ? 'يبدأ سعر التذكرة من' : 'Tickets start from',
                            style:
                                GoogleFonts.cairo(fontSize: 11, color: textSub),
                          ),
                          CurrencyText(
                            event.price,
                            style: GoogleFonts.cairo(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: AppColors.accentGold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: SizedBox(
                          height: 50,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryMauve,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: () {
                              if (!isAuthenticated) {
                                context.push('/login');
                                return;
                              }
                              _showEventBookingModal(
                                  context, event, isAr, isDark);
                            },
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (!isAuthenticated) ...[
                                    const Icon(Icons.login_rounded,
                                        size: 18, color: Colors.white),
                                    const SizedBox(width: 8),
                                  ],
                                  Text(
                                    !isAuthenticated
                                        ? (isAr ? 'تسجيل الدخول' : 'Sign In')
                                        : (isAr
                                            ? 'احجز تذكرتك وموعدك'
                                            : 'Book Tickets & Date'),
                                    style: GoogleFonts.cairo(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      height: 1.25,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
        loading: () => Scaffold(
          backgroundColor: bg,
          body: const Center(
            child: CircularProgressIndicator(color: AppColors.accentGold),
          ),
        ),
        error: (err, _) => Scaffold(
          backgroundColor: bg,
          appBar: AppBar(backgroundColor: Colors.transparent),
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline_rounded,
                    color: AppColors.error, size: 56),
                const SizedBox(height: 12),
                Text(
                  isAr
                      ? 'تعذر تحميل تفاصيل الفعالية'
                      : 'Failed to load event details',
                  style: GoogleFonts.cairo(
                    color: textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryMauve,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () =>
                      ref.refresh(eventDetailProvider(widget.eventId)),
                  child: Text(
                    isAr ? 'إعادة المحاولة' : 'Retry',
                    style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showEventBookingModal(BuildContext context, EventItemModel event,
      bool isAr, bool isDark) async {
    final isAuthenticated = ref.read(authProvider).isAuthenticated;
    if (!isAuthenticated) {
      context.push('/login');
      return;
    }
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => _EventBookingBottomSheet(
        event: event,
        isAr: isAr,
        isDark: isDark,
      ),
    );

    if (result != null && result['success'] == true && context.mounted) {
      final title = result['title']?.toString() ?? event.title;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded,
                  color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isAr
                      ? 'تمت إضافة "$title" إلى السلة بنجاح'
                      : '"$title" added to cart successfully',
                  style: GoogleFonts.cairo(
                      fontWeight: FontWeight.bold, fontSize: 13),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.primaryMauve,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: isAr ? 'عرض السلة' : 'View Cart',
            textColor: AppColors.accentGold,
            onPressed: () {
              if (context.mounted) {
                context.push('/cart');
              }
            },
          ),
        ),
      );
    }
  }

  Widget _buildInfo({
    required IconData icon,
    required String title,
    required String value,
    required Color textPrimary,
    required Color textSub,
  }) {
    return Column(
      children: [
        Icon(icon, color: AppColors.accentGold, size: 20),
        const SizedBox(height: 4),
        Text(
          title,
          style: GoogleFonts.cairo(fontSize: 11, color: textSub),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: GoogleFonts.cairo(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
      ],
    );
  }
}

class _EventBookingBottomSheet extends ConsumerStatefulWidget {
  final EventItemModel event;
  final bool isAr;
  final bool isDark;

  const _EventBookingBottomSheet({
    required this.event,
    required this.isAr,
    required this.isDark,
  });

  @override
  ConsumerState<_EventBookingBottomSheet> createState() =>
      _EventBookingBottomSheetState();
}

class _EventBookingBottomSheetState
    extends ConsumerState<_EventBookingBottomSheet> {
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  final Map<String, int> _ticketQuantities = {};
  final Set<String> _selectedExtras = {};
  bool _isAddingToCart = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.event.ticketTypes.isNotEmpty) {
      for (var t in widget.event.ticketTypes) {
        _ticketQuantities[t.name] =
            (t.name.toLowerCase().contains('standard') ||
                    t.name.toLowerCase().contains('regular') ||
                    t.nameAr?.contains('عادية') == true)
                ? 1
                : 0;
      }
      if (_ticketQuantities.values.every((v) => v == 0)) {
        _ticketQuantities[widget.event.ticketTypes.first.name] = 1;
      }
    } else {
      _ticketQuantities['default'] = 1;
    }
  }

  double _calculateTotal() {
    double total = 0;
    if (widget.event.ticketTypes.isNotEmpty) {
      for (var t in widget.event.ticketTypes) {
        final q = _ticketQuantities[t.name] ?? 0;
        total += (q * t.price);
      }
    } else {
      final unit = widget.event.priceNum;
      total += (unit * (_ticketQuantities['default'] ?? 1));
    }

    for (var extra in widget.event.extraPrices) {
      if (_selectedExtras.contains(extra.name)) {
        total += extra.price;
      }
    }
    return total;
  }

  Future<void> _addToCart() async {
    final isAr = widget.isAr;
    final total = _calculateTotal();

    // 1. Validate ticket quantity
    int totalTickets = 0;
    if (widget.event.ticketTypes.isNotEmpty) {
      for (var t in widget.event.ticketTypes) {
        totalTickets += (_ticketQuantities[t.name] ?? 0);
      }
    } else {
      totalTickets = _ticketQuantities['default'] ?? 1;
    }

    if (totalTickets <= 0) {
      setState(() {
        _errorMessage = isAr
            ? 'يرجى اختيار تذكرة واحدة على الأقل'
            : 'Please select at least one ticket';
      });
      return;
    }

    setState(() {
      _isAddingToCart = true;
      _errorMessage = null;
    });

    try {
      final dateStr =
          '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
      final serviceId = int.tryParse(widget.event.id.toString()) ?? 1;

      // Build ticket_types map matching backend indices
      final tiersMap = <String, Map<String, dynamic>>{};
      if (widget.event.ticketTypes.isNotEmpty) {
        for (int i = 0; i < widget.event.ticketTypes.length; i++) {
          final t = widget.event.ticketTypes[i];
          final q = _ticketQuantities[t.name] ?? 0;
          if (q > 0) {
            tiersMap['$i'] = {'number': q};
          }
        }
      } else {
        tiersMap['0'] = {'number': totalTickets};
      }

      // Build extra prices map preserving exact indices
      final extraPriceMap = <String, Map<String, dynamic>>{};
      for (int i = 0; i < widget.event.extraPrices.length; i++) {
        final e = widget.event.extraPrices[i];
        if (_selectedExtras.contains(e.name)) {
          extraPriceMap['$i'] = {'enable': 1};
        }
      }

      // Get authenticated user info or sensible fallback
      final auth = ref.read(authProvider);
      final name = (auth.userName?.trim().isNotEmpty == true)
          ? auth.userName!.trim()
          : (auth.user?.name?.trim().isNotEmpty == true
              ? auth.user!.name!.trim()
              : 'ضيف');
      final phone = (auth.user?.phone?.trim().isNotEmpty == true)
          ? auth.user!.phone!.trim()
          : '0555123456';
      final email = (auth.userEmail?.trim().isNotEmpty == true)
          ? auth.userEmail!.trim()
          : 'guest@mofeef.com';

      final extraData = <String, dynamic>{
        'ticket_types': tiersMap,
        if (extraPriceMap.isNotEmpty) 'extra_price': extraPriceMap,
        'name': name,
        'email': email,
        'phone': phone,
      };

      // 2. Call backend endpoint POST /booking/addToCart
      final response = await ref.read(bookingRepositoryProvider).addToCart(
            serviceId: serviceId,
            serviceType: 'event',
            startDate: dateStr,
            extraData: extraData,
          );

      // 3. Update local CartNotifier and fetch live cart from server
      ref.read(cartNotifierProvider.notifier).addBookingItem(
            id: (response['id'] ?? response['booking_id'] ?? serviceId)
                .toString(),
            title: widget.event.title,
            total: total,
            serviceType: 'event',
            imageUrl: widget.event.imageUrl,
          );
      try {
        await ref.read(cartNotifierProvider.notifier).fetchCart();
      } catch (_) {}

      if (!mounted) return;
      Navigator.pop(context, {'success': true, 'title': widget.event.title});
    } catch (e) {
      if (!mounted) return;
      final errorText = e
          .toString()
          .replaceAll('Exception: ', '')
          .replaceAll('ServerFailure: ', '');
      setState(() {
        _isAddingToCart = false;
        _errorMessage = errorText;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isAr;
    final isDark = widget.isDark;
    final total = _calculateTotal();

    final cardBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: cardBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isAr ? 'خيارات وتذاكر الفعالية' : 'Event Booking Options',
                  style: GoogleFonts.cairo(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: textSub),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: CachedNetworkImage(
                    imageUrl: widget.event.imageUrl,
                    width: 56,
                    height: 56,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.event.title,
                        style: GoogleFonts.cairo(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.event.location,
                        style: GoogleFonts.cairo(fontSize: 12, color: textSub),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Divider(color: cardBorder, height: 1),
            const SizedBox(height: 16),

            // Date Selector
            Text(
              isAr ? 'تاريخ الحضور' : 'Event Date',
              style: GoogleFonts.cairo(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _selectedDate,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 90)),
                  builder: (context, child) {
                    return Theme(
                      data: Theme.of(context).copyWith(
                        colorScheme: isDark
                            ? const ColorScheme.dark(
                                primary: AppColors.accentGold,
                                surface: AppColors.darkCard,
                                onSurface: AppColors.darkTextPrimary,
                              )
                            : const ColorScheme.light(
                                primary: AppColors.primaryMauve,
                                surface: AppColors.lightCard,
                                onSurface: AppColors.lightTextPrimary,
                              ),
                      ),
                      child: child!,
                    );
                  },
                );
                if (picked != null) {
                  setState(() => _selectedDate = picked);
                }
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF140F1B)
                      : const Color(0xFFFAF7FC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: cardBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.calendar_month_rounded,
                            color: AppColors.accentGold, size: 20),
                        const SizedBox(width: 10),
                        Text(
                          '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}',
                          style: GoogleFonts.cairo(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: textPrimary,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      isAr ? 'تغيير التاريخ' : 'Change Date',
                      style: GoogleFonts.cairo(
                        color: AppColors.primaryMauve,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Ticket Options
            Text(
              isAr ? 'خيارات وفئات التذاكر' : 'Ticket Categories',
              style: GoogleFonts.cairo(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 10),

            if (widget.event.ticketTypes.isNotEmpty)
              ...widget.event.ticketTypes.map((t) {
                final q = _ticketQuantities[t.name] ?? 0;
                final name = t.getDisplayName(isAr);
                final desc = t.getDisplayDesc(isAr);

                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF140F1B)
                        : const Color(0xFFFAF7FC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: q > 0
                          ? AppColors.accentGold.withValues(alpha: 0.6)
                          : cardBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: GoogleFonts.cairo(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: textPrimary,
                              ),
                            ),
                            if (desc != null && desc.isNotEmpty)
                              Text(
                                desc,
                                style: GoogleFonts.cairo(
                                  fontSize: 11,
                                  color: textSub,
                                ),
                              ),
                            CurrencyText(
                              '${t.price.toStringAsFixed(0)} ﷼',
                              style: GoogleFonts.cairo(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.accentGold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(
                                Icons.remove_circle_outline_rounded,
                                color: AppColors.primaryMauve,
                                size: 22),
                            onPressed: q > 0
                                ? () => setState(
                                    () => _ticketQuantities[t.name] = q - 1)
                                : null,
                          ),
                          Text(
                            '$q',
                            style: GoogleFonts.cairo(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.add_circle_outline_rounded,
                                color: AppColors.primaryMauve, size: 22),
                            onPressed: q < t.max
                                ? () => setState(
                                    () => _ticketQuantities[t.name] = q + 1)
                                : null,
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              })
            else
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF140F1B)
                      : const Color(0xFFFAF7FC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: cardBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isAr ? 'عدد التذاكر' : 'Tickets',
                      style: GoogleFonts.cairo(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline_rounded,
                              color: AppColors.primaryMauve),
                          onPressed: (_ticketQuantities['default'] ?? 1) > 1
                              ? () => setState(() =>
                                  _ticketQuantities['default'] =
                                      (_ticketQuantities['default'] ?? 1) - 1)
                              : null,
                        ),
                        Text(
                          '${_ticketQuantities['default'] ?? 1}',
                          style: GoogleFonts.cairo(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline_rounded,
                              color: AppColors.primaryMauve),
                          onPressed: () => setState(() =>
                              _ticketQuantities['default'] =
                                  (_ticketQuantities['default'] ?? 1) + 1),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

            // Extra Services
            if (widget.event.extraPrices.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                isAr ? 'خدمات إضافية اختيارية' : 'Optional Extra Services',
                style: GoogleFonts.cairo(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              ...widget.event.extraPrices.map((extra) {
                final isSelected = _selectedExtras.contains(extra.name);
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: isDark
                        ? const Color(0xFF140F1B)
                        : const Color(0xFFFAF7FC),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: isSelected ? AppColors.accentGold : cardBorder,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: CheckboxListTile(
                      activeColor: AppColors.accentGold,
                      checkColor: Colors.black,
                      title: Text(
                        extra.getDisplayName(isAr),
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: textPrimary,
                        ),
                      ),
                      subtitle: CurrencyText(
                        '+ ${extra.price.toStringAsFixed(0)} ﷼',
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.accentGold,
                        ),
                      ),
                      value: isSelected,
                      onChanged: (val) {
                        setState(() {
                          if (val == true) {
                            _selectedExtras.add(extra.name);
                          } else {
                            _selectedExtras.remove(extra.name);
                          }
                        });
                      },
                    ),
                  ),
                );
              }),
            ],
            if (_errorMessage != null) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.error.withValues(alpha: 0.4),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded,
                        color: AppColors.error, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: GoogleFonts.cairo(
                          color: AppColors.error,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 24),

            // Total & Checkout
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr ? 'المجموع الإجمالي' : 'Total Amount',
                      style: GoogleFonts.cairo(fontSize: 11, color: textSub),
                    ),
                    CurrencyText(
                      '${total.toStringAsFixed(0)} ﷼',
                      style: GoogleFonts.cairo(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: AppColors.accentGold,
                      ),
                    ),
                  ],
                ),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryMauve,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor:
                          AppColors.primaryMauve.withValues(alpha: 0.6),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                    ),
                    onPressed: _isAddingToCart ? null : _addToCart,
                    child: _isAddingToCart
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.add_shopping_cart_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                isAr ? 'إضافة إلى السلة' : 'Add to Cart',
                                style: GoogleFonts.cairo(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
