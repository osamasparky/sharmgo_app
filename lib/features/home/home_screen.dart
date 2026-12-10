import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:modeef/features/tours/data/models/tour_model.dart';
import '../../core/constants/app_colors.dart';
import '../../core/localization/locale_provider.dart';
import '../../core/widgets/saudi_riyal_symbol.dart';
import '../tours/data/repositories/tour_repository.dart';
import '../events/data/event_repository.dart';
import '../museums/data/museum_repository.dart';
import '../cart/data/cart_repository.dart';
import '../cars/data/car_repository.dart';
import '../auth/auth_provider.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class HeroBannerItem {
  final String id;
  final String title;
  final String subtitle;
  final String image;
  final String badge;
  final String route;
  final String actionText;

  const HeroBannerItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.image,
    required this.badge,
    required this.route,
    required this.actionText,
  });
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _bannerIndex = 0;
  int _bannerCount = 0;
  final PageController _pageController = PageController();
  Timer? _bannerTimer;

  @override
  void initState() {
    super.initState();
    _startAutoPlay();
  }

  void _startAutoPlay() {
    _bannerTimer?.cancel();
    _bannerTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_pageController.hasClients) return;
      if (_bannerCount > 1) {
        final nextPage = (_bannerIndex + 1) % _bannerCount;
        _pageController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentLocale = ref.watch(localeProvider);
    final isAr = currentLocale.languageCode == 'ar';

    final authState = ref.watch(authProvider);
    final toursAsync = ref.watch(toursListProvider(null));
    final museumsAsync = ref.watch(museumsListProvider);
    final eventsAsync = ref.watch(eventsListProvider);
    final carsAsync = ref.watch(carsListProvider);
    final cartState = ref.watch(cartNotifierProvider);

    final heroBanners = _getHeroBanners(
      tours: toursAsync.asData?.value,
      cars: carsAsync.asData?.value,
      events: eventsAsync.asData?.value,
      museums: museumsAsync.asData?.value,
      isAr: isAr,
    );
    _bannerCount = heroBanners.length;

    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final cardBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Top Bar: Greeting & Actions (From Figma 02 · الرئيسية)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Greeting & Title
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr
                              ? (authState.userName != null
                                  ? 'مرحباً، ${authState.userName}'
                                  : 'مرحباً بك')
                              : (authState.userName != null
                                  ? 'Welcome, ${authState.userName}'
                                  : 'Welcome'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.cairo(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: textSub,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isAr ? 'إلى أين وجهتك اليوم؟' : 'Where to today?',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.cairo(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),

                  // Actions: Search & Notifications (& Cart if items)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Cart Icon (if has items)
                      if (cartState.items.isNotEmpty) ...[
                        GestureDetector(
                          onTap: () => context.push('/cart'),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: cardBg,
                              border: Border.all(color: cardBorder),
                            ),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Icon(Icons.shopping_bag_outlined,
                                    size: 19, color: textPrimary),
                                Positioned(
                                  top: 5,
                                  right: 5,
                                  child: Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: const BoxDecoration(
                                      color: AppColors.accentGold,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Text(
                                      '${cartState.items.length}',
                                      style: const TextStyle(
                                        color: Colors.black,
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],

                      // Search Button
                      GestureDetector(
                        onTap: () => context.go('/discover'),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: cardBg,
                            border: Border.all(color: cardBorder),
                          ),
                          child: Icon(Icons.search_rounded,
                              size: 19, color: textPrimary),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Notification Button
                      GestureDetector(
                        onTap: () => context.push('/notifications'),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: cardBg,
                            border: Border.all(color: cardBorder),
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Icon(Icons.notifications_none_rounded,
                                  size: 19, color: textPrimary),
                              Positioned(
                                top: 8,
                                right: 9,
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: AppColors.accentGold,
                                    shape: BoxShape.circle,
                                  ),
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
              const SizedBox(height: 18),

              // 2. Featured Hero Banner (Dynamic Real Data from App)
              _buildHeroBanner(context, banners: heroBanners, isAr: isAr),
              const SizedBox(height: 10),

              // Banner Indicator Dots (Dynamic)
              if (heroBanners.length > 1) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(heroBanners.length, (index) {
                    final isActive =
                        (_bannerIndex % heroBanners.length) == index;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: isActive ? 20 : 6,
                      height: 5,
                      decoration: BoxDecoration(
                        color: isActive
                            ? AppColors.accentGold
                            : (isDark
                                ? const Color(0xFF2E243B)
                                : const Color(0xFFDCD2E3)),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 24),
              ] else ...[
                const SizedBox(height: 18),
              ],

              // 3. Categories Grid (الأقسام - 6 Items matching Figma)
              Text(
                isAr ? 'الأقسام' : 'Categories',
                style: GoogleFonts.cairo(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              _buildCategoriesGrid(context, isAr: isAr),
              const SizedBox(height: 28),

              // 4. Featured Museums Section (متاحف مميزة)
              museumsAsync.when(
                data: (museums) {
                  if (museums.isEmpty) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSectionHeader(
                        title: isAr ? 'متاحف مميزة' : 'Featured Museums',
                        onSeeAll: () => context.push('/museums'),
                        isAr: isAr,
                        textPrimary: textPrimary,
                      ),
                      const SizedBox(height: 12),
                      _buildMuseumsRow(context, museums, isAr: isAr),
                      const SizedBox(height: 28),
                    ],
                  );
                },
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
              ),

              // 5. Handpicked Experiences Section (تجارب مختارة)
              toursAsync.when(
                data: (tours) {
                  if (tours.isEmpty) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSectionHeader(
                        title: isAr ? 'تجارب مختارة' : 'Handpicked Experiences',
                        onSeeAll: () => context.push('/trails'),
                        isAr: isAr,
                        textPrimary: textPrimary,
                      ),
                      const SizedBox(height: 12),
                      _buildExperiencesList(context, tours, isAr: isAr),
                      const SizedBox(height: 28),
                    ],
                  );
                },
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
              ),

              // 6. Upcoming Events Section (فعاليات قادمة)
              eventsAsync.when(
                data: (events) {
                  if (events.isEmpty) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSectionHeader(
                        title: isAr ? 'فعاليات قادمة' : 'Upcoming Events',
                        onSeeAll: () => context.push('/events'),
                        isAr: isAr,
                        textPrimary: textPrimary,
                      ),
                      const SizedBox(height: 12),
                      _buildEventsCard(context, events, isAr: isAr),
                      const SizedBox(height: 28),
                    ],
                  );
                },
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 1. Featured Banner Widget
  List<HeroBannerItem> _getHeroBanners({
    required List<TourModel>? tours,
    required List<CarModel>? cars,
    required List<EventItemModel>? events,
    required List<MuseumModel>? museums,
    required bool isAr,
  }) {
    final list = <HeroBannerItem>[];

    // 1. Real Featured Tours from API
    if (tours != null && tours.isNotEmpty) {
      final validTours = tours
          .where((t) =>
              (t.imageUrl != null && t.imageUrl!.isNotEmpty) ||
              (t.bannerUrl != null && t.bannerUrl!.isNotEmpty))
          .toList();
      for (final tour in validTours.take(3)) {
        final loc = (tour.locationName != null && tour.locationName!.isNotEmpty)
            ? tour.locationName!
            : (isAr ? 'جولة سياحية' : 'Tour');
        final img = (tour.bannerUrl != null && tour.bannerUrl!.isNotEmpty)
            ? tour.bannerUrl!
            : (tour.imageUrl ?? '');
        list.add(
          HeroBannerItem(
            id: 'tour_${tour.id}',
            title: tour.title,
            subtitle:
                '$loc · ${tour.price.toStringAsFixed(0)} ${isAr ? "ريال" : "SAR"}',
            image: img,
            badge: isAr ? 'تجربة مميزة' : 'Featured Tour',
            route: '/tour/${tour.id}',
            actionText: isAr ? 'احجز الآن' : 'Book Now',
          ),
        );
      }
    }

    // 2. Real Luxury Cars from API
    if (cars != null && cars.isNotEmpty) {
      final validCars = cars.where((c) => c.imageUrl.isNotEmpty).toList();
      for (final car in validCars.take(2)) {
        final loc = (car.locationName != null && car.locationName!.isNotEmpty)
            ? car.locationName!
            : (isAr ? 'جدة' : 'Jeddah');
        list.add(
          HeroBannerItem(
            id: 'car_${car.id}',
            title: car.title,
            subtitle:
                '$loc · ${car.price.toStringAsFixed(0)} ${isAr ? "ريال / يوم" : "SAR / day"}',
            image: car.imageUrl,
            badge: isAr ? 'سيارة فاخرة' : 'Luxury Car',
            route: '/car/${car.id}',
            actionText: isAr ? 'استأجر الآن' : 'Rent Now',
          ),
        );
      }
    }

    // 3. Real Events from API if available
    if (events != null && events.isNotEmpty) {
      final validEvents = events.where((e) => e.imageUrl.isNotEmpty).toList();
      for (final event in validEvents.take(2)) {
        final loc = event.location.isNotEmpty
            ? event.location
            : (isAr ? 'فعالية' : 'Event');
        final priceDisplay = event.priceNumeric > 0
            ? '${event.priceNumeric.toStringAsFixed(0)} ${isAr ? "ريال" : "SAR"}'
            : (isAr ? 'مجاناً' : 'Free');
        list.add(
          HeroBannerItem(
            id: 'event_${event.id}',
            title: event.title,
            subtitle: '$loc · $priceDisplay',
            image: event.imageUrl,
            badge: isAr ? 'فعالية قادمة' : 'Upcoming Event',
            route: '/event/${event.id}',
            actionText: isAr ? 'احجز تذكرتك' : 'Book Ticket',
          ),
        );
      }
    }

    // 4. Real Museums from API if available
    if (museums != null && museums.isNotEmpty) {
      final validMuseums = museums
          .where((m) =>
              (m.imageUrl != null && m.imageUrl!.isNotEmpty) ||
              (m.bannerUrl != null && m.bannerUrl!.isNotEmpty))
          .toList();
      for (final museum in validMuseums.take(2)) {
        final loc =
            (museum.locationName != null && museum.locationName!.isNotEmpty)
                ? museum.locationName!
                : (isAr ? 'متحف' : 'Museum');
        final img = (museum.bannerUrl != null && museum.bannerUrl!.isNotEmpty)
            ? museum.bannerUrl!
            : (museum.imageUrl ?? '');
        list.add(
          HeroBannerItem(
            id: 'museum_${museum.id}',
            title: museum.title,
            subtitle:
                '$loc · ${museum.price.toStringAsFixed(0)} ${isAr ? "ريال" : "SAR"}',
            image: img,
            badge: isAr ? 'متحف مميز' : 'Featured Museum',
            route: '/museum/${museum.id}',
            actionText: isAr ? 'احجز تذكرتك' : 'Book Ticket',
          ),
        );
      }
    }

    // 5. Graceful fallback if no items yet (e.g. while first API load is finishing)
    if (list.isEmpty) {
      list.addAll([
        HeroBannerItem(
          id: 'fb_1',
          title: isAr ? 'مسار جدة التاريخية' : 'Historic Jeddah Tour',
          subtitle:
              isAr ? 'جدة · تجربة تراثية فريدة' : 'Jeddah · Unique Heritage',
          image:
              'https://modeef-e.com/uploads/0000/133/2026/10/18/msgd-algfaly.JPG',
          badge: isAr ? 'مميز' : 'Featured',
          route: '/trails',
          actionText: isAr ? 'احجز الآن' : 'Book Now',
        ),
        HeroBannerItem(
          id: 'fb_2',
          title: isAr ? 'أسطول سيارات فاخرة' : 'Luxury Fleet Rental',
          subtitle: isAr
              ? 'أحدث السيارات مع سائق خاص'
              : 'Premium Cars with Chauffeur',
          image:
              'https://modeef-e.com/uploads/0000/133/2026/10/27/whatsapp-image-2026-10-27-at-125623-pm-4.jpeg',
          badge: isAr ? 'سيارات' : 'Cars',
          route: '/cars',
          actionText: isAr ? 'استأجر الآن' : 'Rent Now',
        ),
      ]);
    }

    return list;
  }

  Widget _buildHeroBanner(
    BuildContext context, {
    required List<HeroBannerItem> banners,
    required bool isAr,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SizedBox(
      height: 200,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: PageView.builder(
          controller: _pageController,
          itemCount: banners.length,
          onPageChanged: (idx) => setState(() => _bannerIndex = idx),
          itemBuilder: (context, index) {
            final b = banners[index];
            return GestureDetector(
              onTap: () => context.push(b.route),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Real Image from API
                  CachedNetworkImage(
                    imageUrl: b.image,
                    fit: BoxFit.cover,
                    placeholder: (_, __) => Container(
                      color: isDark
                          ? const Color(0xFF1B1424)
                          : const Color(0xFFF0EBF4),
                      child: const Center(
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.accentGold,
                        ),
                      ),
                    ),
                    errorWidget: (_, __, ___) => Container(
                      color: isDark
                          ? const Color(0xFF1B1424)
                          : const Color(0xFFF0EBF4),
                      child: const Center(
                        child: Icon(
                          Icons.image_outlined,
                          color: Colors.white24,
                          size: 40,
                        ),
                      ),
                    ),
                  ),

                  // Dark Plum Vignette Gradient
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.15),
                          Colors.black.withValues(alpha: 0.55),
                          Colors.black.withValues(alpha: 0.92),
                        ],
                        stops: const [0.0, 0.45, 1.0],
                      ),
                    ),
                  ),

                  // Top Badge
                  Positioned(
                    top: 14,
                    right: isAr ? 14 : null,
                    left: isAr ? null : 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.accentGold,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        b.badge,
                        style: GoogleFonts.cairo(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ),

                  // Content Bottom
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 14,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                b.title,
                                style: GoogleFonts.cairo(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  height: 1.25,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 3),
                              CurrencyText(
                                b.subtitle,
                                style: GoogleFonts.cairo(
                                  fontSize: 12,
                                  color: Colors.white.withValues(alpha: 0.85),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          onPressed: () => context.push(b.route),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryMauve,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            minimumSize: const Size(60, 36),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 6),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              b.actionText,
                              style: GoogleFonts.cairo(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                height: 1.25,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildCategoriesGrid(BuildContext context, {required bool isAr}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final cardBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    final categories = [
      {
        'label': isAr ? 'الفعاليات' : 'Events',
        'icon': Icons.calendar_today_outlined,
        'route': '/events',
      },
      {
        'label': isAr ? 'المتاحف' : 'Museums',
        'icon': Icons.account_balance_outlined,
        'route': '/museums',
      },
      {
        'label': isAr ? 'الجولات' : 'Tours',
        'icon': Icons.auto_awesome_outlined,
        'route': '/trails',
      },
      {
        'label': isAr ? ' المرشدون السياحيون' : 'Tour Guides',
        'icon': Icons.person_pin_outlined,
        'route': '/guides',
      },
      {
        'label': isAr ? 'تأجير السيارات' : 'Car rental',
        'icon': Icons.directions_car_outlined,
        'route': '/cars',
      },
      {
        'label': isAr ? 'متجر الهدايا' : 'Gift Shop',
        'icon': Icons.shopping_bag_outlined,
        'route': '/store',
      },
    ];

    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1.15,
      ),
      itemCount: categories.length,
      itemBuilder: (context, index) {
        final cat = categories[index];
        return GestureDetector(
          onTap: () => context.push(cat['route'] as String),
          child: Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: cardBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  cat['icon'] as IconData,
                  size: 26,
                  color:
                      isDark ? const Color(0xFFC4B3D4) : AppColors.primaryMauve,
                ),
                const SizedBox(height: 8),
                Text(
                  cat['label'] as String,
                  style: GoogleFonts.cairo(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // 3. Featured Museums Row (Side by Side)
  Widget _buildMuseumsRow(BuildContext context, List<MuseumModel> museums,
      {required bool isAr}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final cardBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    if (museums.isEmpty) {
      return const SizedBox.shrink();
    }

    final displayItems = museums.take(2).toList();

    return Row(
      children: [
        for (int i = 0; i < displayItems.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(
            child: GestureDetector(
              onTap: () => context.push('/museum/${displayItems[i].id}'),
              child: Container(
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: cardBorder),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CachedNetworkImage(
                      imageUrl: (displayItems[i].imageUrl != null &&
                              displayItems[i].imageUrl!.isNotEmpty)
                          ? displayItems[i].imageUrl!
                          : 'https://images.unsplash.com/photo-1544620347-c4fd4a3d5957?w=800&q=80',
                      height: 110,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(
                        height: 110,
                        color: cardBorder,
                        child: const Center(
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primaryMauve,
                          ),
                        ),
                      ),
                      errorWidget: (_, __, ___) => Container(
                        height: 110,
                        color: cardBorder,
                        child: Icon(Icons.museum_outlined,
                            color: textSub, size: 36),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayItems[i].title,
                            style: GoogleFonts.cairo(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Icon(Icons.location_on_outlined,
                                  size: 13, color: textSub),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  displayItems[i].locationName ??
                                      (isAr ? 'المملكة' : 'KSA'),
                                  style: GoogleFonts.cairo(
                                    fontSize: 11.5,
                                    color: textSub,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.star_rounded,
                                      size: 16, color: AppColors.accentGold),
                                  const SizedBox(width: 2),
                                  Text(
                                    displayItems[i].rating.toStringAsFixed(1),
                                    style: GoogleFonts.cairo(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                              CurrencyText(
                                displayItems[i].isFree
                                    ? (isAr ? 'مجاني' : 'Free')
                                    : '${displayItems[i].price.toStringAsFixed(0)} ${isAr ? 'ر.س' : 'SAR'}',
                                style: GoogleFonts.cairo(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.accentGold,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  // 4. Handpicked Experiences List
  Widget _buildExperiencesList(BuildContext context, List<dynamic> tours,
      {required bool isAr}) {
    if (tours.isEmpty) {
      return const SizedBox.shrink();
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final cardBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final defaultExperiences = [
      {
        'id': '17',
        'title':
            isAr ? 'جولة تاريخية في الدرعية' : 'Historical Tour in Diriyah',
        'guide':
            isAr ? 'مع سعد الدوسري · الرياض' : 'With Saad Al-Dossari · Riyadh',
        'image':
            'https://images.unsplash.com/photo-1590073844006-33379778ae09?w=800&q=80',
      },
      {
        'id': '18',
        'title':
            isAr ? 'ليلة لرصد النجوم في العلا' : 'Stargazing Night in AlUla',
        'guide':
            isAr ? 'مع نور الغامدي · العلا' : 'With Nour Al-Ghamdi · AlUla',
        'image':
            'https://images.unsplash.com/photo-1518709268805-4e9042af9f23?w=800&q=80',
      },
      {
        'id': '19',
        'title': isAr
            ? 'غوص وتراث بحري في جدة'
            : 'Diving & Marine Heritage in Jeddah',
        'guide':
            isAr ? 'مع خالد الزهراني · البحر الأحمر' : 'With Khaled · Red Sea',
        'image':
            'https://images.unsplash.com/photo-1544551763-46a013bb70d5?w=800&q=80',
      },
    ];

    final items = tours.isNotEmpty
        ? tours.take(3).map((t) {
            return {
              'id': t.id.toString(),
              'title': t.title.toString(),
              'guide': t.locationName != null
                  ? '${isAr ? 'الوجهة: ' : 'Location: '}${t.locationName}'
                  : (isAr ? 'المملكة العربية السعودية' : 'Saudi Arabia'),
              'image': t.imageUrl ?? defaultExperiences.first['image']!,
            };
          }).toList()
        : defaultExperiences;

    return Column(
      children: items.map((item) {
        return GestureDetector(
          onTap: () => context.push('/experience/${item['id']}'),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: cardBorder),
            ),
            child: Row(
              children: [
                // Chevron icon
                Icon(
                  isAr
                      ? Icons.chevron_left_rounded
                      : Icons.chevron_right_rounded,
                  color: textSub,
                  size: 22,
                ),
                const SizedBox(width: 8),

                // Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['title']!,
                        style: GoogleFonts.cairo(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item['guide']!,
                        style: GoogleFonts.cairo(
                          fontSize: 11.5,
                          color: textSub,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF261D30)
                              : const Color(0xFFF1E9F5),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          isAr ? 'تجربة' : 'Experience',
                          style: GoogleFonts.cairo(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? const Color(0xFFC7B5D6)
                                : AppColors.primaryMauve,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),

                // Thumbnail Image
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: CachedNetworkImage(
                    imageUrl: item['image']!,
                    width: 76,
                    height: 76,
                    fit: BoxFit.cover,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  // 5. Upcoming Events Card
  Widget _buildEventsCard(BuildContext context, List<dynamic> events,
      {required bool isAr}) {
    if (events.isEmpty) {
      return const SizedBox.shrink();
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSub =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final firstEvent = events.isNotEmpty ? events.first : null;
    final title = firstEvent?.title ??
        (isAr ? 'موسم الرياض التراثي' : 'Riyadh Heritage Season');
    final loc = firstEvent?.locationName ??
        (isAr ? 'الرياض · قريباً' : 'Riyadh · Soon');
    final id = firstEvent?.id?.toString() ?? '12';

    return GestureDetector(
      onTap: () => context.push('/event/$id'),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.accentGold.withValues(alpha: 0.4),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.accentGold.withValues(alpha: 0.08),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.cairo(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    loc,
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      color: textSub,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.confirmation_number_outlined,
                          size: 14, color: AppColors.accentGold),
                      const SizedBox(width: 5),
                      Text(
                        isAr ? 'تذاكر متاحة' : 'Tickets Available',
                        style: GoogleFonts.cairo(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: AppColors.accentGold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),

            // Date Badge Block
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color:
                    isDark ? const Color(0xFF261D32) : const Color(0xFFEDE4F4),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '--',
                    style: GoogleFonts.cairo(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: textPrimary,
                      height: 1.0,
                    ),
                  ),
                  Text(
                    isAr ? 'الشهر' : 'Month',
                    style: GoogleFonts.cairo(
                      fontSize: 10,
                      color: textSub,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Section Header with "عرض الكل >"
  Widget _buildSectionHeader({
    required String title,
    required VoidCallback onSeeAll,
    required bool isAr,
    required Color textPrimary,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: GoogleFonts.cairo(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        GestureDetector(
          onTap: onSeeAll,
          child: Row(
            children: [
              Text(
                isAr ? 'عرض الكل' : 'View All',
                style: GoogleFonts.cairo(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.accentGold,
                ),
              ),
              Icon(
                isAr ? Icons.chevron_right : Icons.chevron_left,
                size: 16,
                color: AppColors.accentGold,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
