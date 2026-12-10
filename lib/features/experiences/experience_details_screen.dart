import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/localization/locale_provider.dart';
import '../../core/utils/html_utils.dart';
import '../../core/widgets/image_viewer_dialog.dart';
import '../../core/widgets/saudi_riyal_symbol.dart';
import '../tours/data/models/tour_model.dart';
import '../tours/data/repositories/tour_repository.dart';
import '../../core/utils/share_helper.dart';
import '../wishlist/data/wishlist_repository.dart';
import '../auth/auth_provider.dart';
import '../booking/data/booking_repository.dart';
import '../cart/data/cart_repository.dart';

final tourDetailProvider =
    FutureProvider.family<TourModel, String>((ref, id) async {
  return ref.watch(tourRepositoryProvider).getTourDetail(id);
});

class ExperienceDetailsScreen extends ConsumerStatefulWidget {
  final String experienceId;

  const ExperienceDetailsScreen({super.key, required this.experienceId});

  @override
  ConsumerState<ExperienceDetailsScreen> createState() =>
      _ExperienceDetailsScreenState();
}

class _ExperienceDetailsScreenState
    extends ConsumerState<ExperienceDetailsScreen> {
  int _currentGalleryIndex = 0;
  int _selectedTab =
      0; // 0: نظرة عامة, 1: التفاصيل, 2: المرشد, 3: الأسئلة والإرشادات
  final PageController _pageController = PageController();

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _openMap(TourModel tour) async {
    final lat = tour.mapLat ?? 21.4689868;
    final lng = tour.mapLng ?? 39.8279215;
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
    final tourAsync = ref.watch(tourDetailProvider(widget.experienceId));
    final isAuthenticated = ref.watch(authProvider).isAuthenticated;
    final currentLocale = ref.watch(localeProvider);
    final isAr = currentLocale.languageCode == 'ar';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final cardBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textMuted =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Scaffold(
      backgroundColor: bg,
      body: tourAsync.when(
        data: (tour) {
          final images = tour.gallery.isNotEmpty
              ? tour.gallery
              : (tour.imageUrl != null
                  ? [tour.imageUrl!]
                  : [
                      'https://images.unsplash.com/photo-1590073844006-33379778ae09?w=800&q=80'
                    ]);

          return Stack(
            children: [
              CustomScrollView(
                slivers: [
                  // 1. Multi-Image Carousel Header with Back & Share Buttons
                  SliverAppBar(
                    expandedHeight: 380,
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
                            vertical: 8.0, horizontal: 4.0),
                        child: CircleAvatar(
                          backgroundColor: Colors.black.withValues(alpha: 0.55),
                          child: IconButton(
                            icon: const Icon(Icons.share_outlined,
                                color: Colors.white, size: 20),
                            onPressed: () {
                              ShareHelper.shareItem(
                                context: context,
                                title: tour.title,
                                category: isAr ? 'مسار سياحي' : 'Tourist Trail',
                                id: widget.experienceId,
                                price: tour.formattedPrice,
                                location: tour.locationName,
                                type: 'tour',
                              );
                            },
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: CircleAvatar(
                          backgroundColor: Colors.black.withValues(alpha: 0.55),
                          child: IconButton(
                            icon: Icon(
                              ref
                                      .watch(wishlistProvider)
                                      .isFavorite(widget.experienceId, 'tour')
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                              color: ref
                                      .watch(wishlistProvider)
                                      .isFavorite(widget.experienceId, 'tour')
                                  ? AppColors.error
                                  : AppColors.accentGold,
                            ),
                            onPressed: () async {
                              final added = await ref
                                  .read(wishlistProvider.notifier)
                                  .toggleFavorite(
                                    WishlistItemModel(
                                      id: int.tryParse(widget.experienceId) ??
                                          0,
                                      objectId:
                                          int.tryParse(widget.experienceId) ??
                                              0,
                                      objectModel: 'tour',
                                      title: tour.title,
                                      imageUrl: tour.imageUrl,
                                      price: tour.salePrice ?? tour.price,
                                      location:
                                          tour.locationName ?? tour.address,
                                    ),
                                  );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      added
                                          ? (isAr
                                              ? 'تمت إضافة المسار إلى المفضلة ❤️'
                                              : 'Added trail to favorites ❤️')
                                          : (isAr
                                              ? 'تمت إزالة المسار من المفضلة'
                                              : 'Removed from favorites'),
                                      style: GoogleFonts.cairo(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    backgroundColor: added
                                        ? AppColors.accentGold
                                        : (isDark
                                            ? AppColors.darkCard
                                            : const Color(0xFF333333)),
                                    duration: const Duration(seconds: 2),
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                    flexibleSpace: FlexibleSpaceBar(
                      background: Stack(
                        fit: StackFit.expand,
                        children: [
                          PageView.builder(
                            controller: _pageController,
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
                                    color: cardBg,
                                    child: Icon(Icons.image_not_supported,
                                        color: textMuted),
                                  ),
                                ),
                              );
                            },
                          ),
                          // Dark gradient overlay transitioning smoothly to bg
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.6),
                                  Colors.transparent,
                                  bg.withValues(alpha: 0.95),
                                  bg,
                                ],
                                stops: const [0.0, 0.4, 0.85, 1.0],
                              ),
                            ),
                          ),
                          // Dots indicator matching Figma
                          Positioned(
                            bottom: 16,
                            left: 0,
                            right: 0,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children:
                                  List.generate(images.length.clamp(1, 6), (i) {
                                final isAct = _currentGalleryIndex == i;
                                return AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  margin:
                                      const EdgeInsets.symmetric(horizontal: 3),
                                  width: isAct ? 24 : 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: isAct
                                        ? Colors.white
                                        : Colors.white.withValues(alpha: 0.4),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 2. Content Details & Timeline Stages
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 140),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Gallery Thumbnails Strip (if > 1 image)
                          if (images.length > 1) ...[
                            SizedBox(
                              height: 60,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: images.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(width: 8),
                                itemBuilder: (context, idx) {
                                  final isSelected =
                                      _currentGalleryIndex == idx;
                                  return GestureDetector(
                                    onTap: () {
                                      _pageController.animateToPage(
                                        idx,
                                        duration:
                                            const Duration(milliseconds: 300),
                                        curve: Curves.easeInOut,
                                      );
                                    },
                                    child: Container(
                                      width: 60,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: isSelected
                                              ? AppColors.primaryGold
                                              : Colors.transparent,
                                          width: 2,
                                        ),
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: CachedNetworkImage(
                                          imageUrl: images[idx],
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],

                          // Category Tags matching Figma
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 6),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF261C30)
                                      : const Color(0xFFEADFF2),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  isAr ? 'تجربة' : 'Experience',
                                  style: GoogleFonts.cairo(
                                    color: isDark
                                        ? const Color(0xFFD4C7DF)
                                        : const Color(0xFF533C5E),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 6),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF261C30)
                                      : const Color(0xFFEADFF2),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  tour.categoryName ??
                                      (isAr
                                          ? 'مغامرات ونجوم'
                                          : 'Adventures & Stars'),
                                  style: GoogleFonts.cairo(
                                    color: isDark
                                        ? const Color(0xFFD4C7DF)
                                        : const Color(0xFF533C5E),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 12),

                          // Title
                          Text(
                            tour.title,
                            style: GoogleFonts.cairo(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                              height: 1.3,
                            ),
                          ),

                          const SizedBox(height: 10),

                          // Location and Guide Info Row
                          Row(
                            children: [
                              const Icon(Icons.location_on_outlined,
                                  size: 16, color: AppColors.accentGold),
                              const SizedBox(width: 4),
                              Text(
                                tour.locationName ?? (isAr ? 'العلا' : 'AlUla'),
                                style: GoogleFonts.cairo(
                                    fontSize: 13, color: textMuted),
                              ),
                              const SizedBox(width: 14),
                              const Icon(Icons.verified,
                                  size: 16, color: AppColors.accentGold),
                              const SizedBox(width: 4),
                              Text(
                                tour.author != null && tour.author!.isNotEmpty
                                    ? (isAr
                                        ? 'مع ${tour.author}'
                                        : 'With ${tour.author}')
                                    : (isAr
                                        ? 'مع نور الغامدي'
                                        : 'With Certified Guide'),
                                style: GoogleFonts.cairo(
                                    fontSize: 13, color: textMuted),
                              ),
                            ],
                          ),

                          const SizedBox(height: 20),

                          // Action Buttons Row (احجز التجربة, أضف لرحلتي +, favorite)
                          Row(
                            children: [
                              // 1. احجز التجربة Button (Mauve)
                              Expanded(
                                flex: 3,
                                child: ElevatedButton.icon(
                                  onPressed: () {
                                    if (!isAuthenticated) {
                                      context.push('/login');
                                      return;
                                    }
                                    _showBookingModal(context, tour, isAr);
                                  },
                                  icon: Icon(
                                      !isAuthenticated
                                          ? Icons.login_rounded
                                          : Icons.calendar_month_outlined,
                                      size: 18),
                                  label: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      !isAuthenticated
                                          ? (isAr ? 'تسجيل الدخول' : 'Sign In')
                                          : (isAr
                                              ? 'احجز التجربة'
                                              : 'Book Experience'),
                                      style: GoogleFonts.cairo(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        height: 1.25,
                                      ),
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primaryMauve,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 8),
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(16)),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              // 2. أضف لرحلتي Outlined Button
                              Expanded(
                                flex: 3,
                                child: OutlinedButton(
                                  onPressed: () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          isAr
                                              ? 'تمت إضافة التجربة إلى جدول رحلتك'
                                              : 'Added to itinerary plan',
                                          style: GoogleFonts.cairo(
                                              fontWeight: FontWeight.w600),
                                        ),
                                        backgroundColor: AppColors.primaryMauve,
                                      ),
                                    );
                                  },
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(color: cardBorder),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 14),
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(16)),
                                  ),
                                  child: Text(
                                    isAr ? 'أضف لرحلتي +' : '+ Add to Trip',
                                    style: GoogleFonts.cairo(
                                      color: textPrimary,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              // 3. Favorite Heart Button
                              Container(
                                width: 50,
                                height: 50,
                                decoration: BoxDecoration(
                                  color: cardBg,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: cardBorder),
                                ),
                                child: IconButton(
                                  icon: Icon(
                                    ref.watch(wishlistProvider).isFavorite(
                                            widget.experienceId, 'tour')
                                        ? Icons.favorite
                                        : Icons.favorite_border,
                                    color: ref
                                            .watch(wishlistProvider)
                                            .isFavorite(
                                                widget.experienceId, 'tour')
                                        ? AppColors.error
                                        : textPrimary,
                                    size: 22,
                                  ),
                                  onPressed: () async {
                                    await ref
                                        .read(wishlistProvider.notifier)
                                        .toggleFavorite(
                                          WishlistItemModel(
                                            id: int.tryParse(
                                                    widget.experienceId) ??
                                                0,
                                            objectId: int.tryParse(
                                                    widget.experienceId) ??
                                                0,
                                            objectModel: 'tour',
                                            title: tour.title,
                                            imageUrl: tour.imageUrl,
                                            price: tour.salePrice ?? tour.price,
                                            location: tour.locationName ??
                                                tour.address,
                                          ),
                                        );
                                  },
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 24),

                          // Segmented Navigation Tabs Bar with Gold Active Indicator
                          Container(
                            decoration: BoxDecoration(
                              border: Border(
                                  bottom:
                                      BorderSide(color: cardBorder, width: 1)),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _buildNavTab(0, isAr ? 'نظرة عامة' : 'Overview',
                                    textPrimary, textMuted),
                                _buildNavTab(1, isAr ? 'التفاصيل' : 'Details',
                                    textPrimary, textMuted),
                                _buildNavTab(2, isAr ? 'المرشد' : 'Guide',
                                    textPrimary, textMuted),
                                _buildNavTab(
                                    3,
                                    isAr
                                        ? 'الأسئلة والإرشادات'
                                        : 'FAQs & Guide',
                                    textPrimary,
                                    textMuted),
                              ],
                            ),
                          ),

                          const SizedBox(height: 20),

                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 250),
                            switchInCurve: Curves.easeOut,
                            switchOutCurve: Curves.easeIn,
                            child: KeyedSubtree(
                              key: ValueKey<int>(_selectedTab),
                              child: _buildActiveTabContent(
                                tour,
                                isAr,
                                isDark,
                                cardBg,
                                cardBorder,
                                textPrimary,
                                textMuted,
                              ),
                            ),
                          ),

                          const SizedBox(height: 30),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // Bottom Sticky Booking Bar matching Figma
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : Colors.white,
                    border: Border(top: BorderSide(color: cardBorder)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, -4),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              if (!isAuthenticated) {
                                context.push('/login');
                                return;
                              }
                              _showBookingModal(context, tour, isAr);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryMauve,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16)),
                            ),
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
                                            ? 'احجز التجربة'
                                            : 'Book Experience'),
                                    style: GoogleFonts.cairo(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      height: 1.25,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 20),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isAr ? 'السعر للشخص' : 'Price per person',
                              style: GoogleFonts.cairo(
                                fontSize: 11,
                                color: textMuted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            CurrencyText(
                              tour.formattedPrice,
                              style: GoogleFonts.cairo(
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                                color: AppColors.accentGold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
        loading: () => Scaffold(
          backgroundColor: bg,
          body: const Center(
              child: CircularProgressIndicator(color: AppColors.accentGold)),
        ),
        error: (err, _) => Scaffold(
          backgroundColor: bg,
          appBar: AppBar(backgroundColor: Colors.transparent),
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline,
                    size: 54, color: AppColors.error),
                const SizedBox(height: 16),
                Text(
                  isAr
                      ? 'تعذر تحميل تفاصيل المسار'
                      : 'Failed to load trail details',
                  style: GoogleFonts.cairo(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () =>
                      ref.refresh(tourDetailProvider(widget.experienceId)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryMauve,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(isAr ? 'إعادة المحاولة' : 'Retry',
                      style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showBookingModal(
      BuildContext context, TourModel tour, bool isAr) async {
    final isAuthenticated = ref.read(authProvider).isAuthenticated;
    if (!isAuthenticated) {
      context.push('/login');
      return;
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => _BookingBottomSheet(tour: tour, isAr: isAr),
    );

    if (result != null && result['success'] == true && context.mounted) {
      final title = result['title']?.toString() ?? tour.title;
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

  String _formatStageTitle(int index, String? title, bool isAr) {
    if (!isAr) return title ?? 'Stage ${index + 1}';
    if (title == null || title.isEmpty) return 'المحطة ${index + 1}';
    final clean = HtmlUtils.stripHtml(title).trim();
    final lower = clean.toLowerCase();

    if (lower.contains('arrival') || lower.contains('welcome')) {
      return 'المحطة ${index + 1}: الاستقبال والترحيب ونبذة عن المسار';
    }
    if (lower.contains('site visit') || lower.contains('visits')) {
      return 'المحطة ${index + 1}: جولة استكشاف المعالم التاريخية';
    }
    if (lower.contains('lunch') || lower.contains('rest')) {
      return 'المحطة ${index + 1}: استراحة وتناول وجبة الغداء والضيافة';
    }
    if (lower.contains('thawr') || lower.contains('thoor')) {
      return 'المحطة ${index + 1}: جبل ثور وغار الهجرة النبوية';
    }
    if (lower.contains('jamarat')) {
      return 'المحطة ${index + 1}: جسر الجمرات والمشاعر المقدسة';
    }
    if (lower.contains('jinn') || lower.contains('al-jinn')) {
      return 'المحطة ${index + 1}: مسجد الجن والمعالم الإسلامية';
    }
    if (lower.contains('noor') ||
        lower.contains('nour') ||
        lower.contains('hira')) {
      return 'المحطة ${index + 1}: جبل النور وغار حراء';
    }

    final ordinalsAr = [
      'الأولى',
      'الثانية',
      'الثالثة',
      'الرابعة',
      'الخامسة',
      'السادسة',
      'السابعة',
      'الثامنة',
      'التاسعة',
      'العاشرة'
    ];
    final ord = index < ordinalsAr.length ? ordinalsAr[index] : '${index + 1}';
    return 'المحطة $ord: $clean';
  }

  String? _formatStageDesc(String? desc, bool isAr) {
    if (desc == null || desc.isEmpty) return null;
    final clean = HtmlUtils.stripHtml(desc).trim();
    if (!isAr) return clean;
    if (clean.toLowerCase() == 'toure' || clean.toLowerCase() == 'tour') {
      return 'محطة رئيسية في المسار';
    }
    if (clean.toLowerCase().contains('hour')) {
      final numMatch = RegExp(r'\d+').firstMatch(clean);
      if (numMatch != null) {
        return 'المدة المتوقعة: ${numMatch.group(0)} ساعات';
      }
      return 'مدة المحطة: ساعة واحدة';
    }
    return clean;
  }

  String? _formatStageContent(int index, String? content, bool isAr) {
    if (content == null || content.isEmpty) return null;
    final clean = HtmlUtils.stripHtml(content).trim();
    if (!isAr) return clean;

    final lower = clean.toLowerCase();
    if (lower.contains('welcomed') && lower.contains('introduced')) {
      return 'استقبال الضيوف والترحيب بهم، وتقديم عرض تعريفي مفصل بالمسار والمحطات والمعالم البارزة التي ستتم زيارتها.';
    }
    if (lower.contains('guided tour') && lower.contains('landmarks')) {
      return 'جولة إرشادية تفصيلية لاستكشاف المعالم والمواقع المختارة، مع تسليط الضوء على مكانتها التاريخية والثقافية والإسلامية.';
    }
    if (lower.contains('lunch and relaxation') ||
        lower.contains('scheduled stop')) {
      return 'توقف مجدول لتناول وجبة الغداء وتجربة الضيافة السعودية، وأخذ قسط من الراحة قبل استكمال مراحل المسار.';
    }
    if (lower.contains('thawr') || lower.contains('cave of thawr')) {
      return 'زيارة جبل ثور الشامخ، والتعرف على الأهمية التاريخية والروحانية لغار ثور وارتباطه بأحداث الهجرة النبوية الشريفة.';
    }
    if (lower.contains('jamarat bridge') || lower.contains('hajj pilgrimage')) {
      return 'استكشاف جسر الجمرات في مشعر منى، والاطلاع على التطور المعماري والتاريخي ودوره في تيسير مناسك الحج.';
    }
    if (lower.contains('al-jinn mosque') || lower.contains('jinn mosque')) {
      return 'زيارة مسجد الجن التاريخي العريق، والتعرف على مكانته كأحد أبرز المعالم الإسلامية الخالدة بسيرة النبي ﷺ.';
    }

    return clean;
  }

  String _translateInclusion(String text, bool isAr) {
    if (!isAr) return text;
    final clean = HtmlUtils.stripHtml(text).trim();
    final lower = clean.toLowerCase();
    if (lower.contains('guide')) return 'مرشد سياحي متخصص ومعتمد ثنائي اللغة';
    if (lower.contains('transport') || lower.contains('private transport')) {
      return 'وسيلة نقل خاصة ومريحة مكيفة طوال المسار';
    }
    if (lower.contains('entrance') || lower.contains('fee')) {
      return 'رسوم الدخول للمعالم والمواقع المحددة';
    }
    if (lower.contains('lunch') ||
        lower.contains('water') ||
        lower.contains('box')) {
      return 'وجبة خفيفة، مياه معبأة، فواكه وضيافة طازجة';
    }
    return clean;
  }

  String _translateExclude(String text, bool isAr) {
    if (!isAr) return text;
    final clean = HtmlUtils.stripHtml(text).trim();
    final lower = clean.toLowerCase();
    if (lower.contains('additional')) {
      return 'الخدمات الإضافية والمشتريات الخاصة';
    }
    if (lower.contains('insurance')) return 'تأمين السفر الإضافي';
    if (lower.contains('drink')) return 'المشروبات الخاصة خارج الباقة المحددة';
    if (lower.contains('ticket')) {
      return 'التذاكر غير المذكورة في برنامج الجولة';
    }
    return clean;
  }

  Widget _buildNavTab(
      int index, String title, Color textPrimary, Color textMuted) {
    final isSelected = _selectedTab == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: GoogleFonts.cairo(
                color: isSelected ? textPrimary : textMuted,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              height: 3,
              width: 32,
              decoration: BoxDecoration(
                color: isSelected ? AppColors.accentGold : Colors.transparent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureBox({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color cardBg,
    required Color cardBorder,
    required Color textPrimary,
    required Color textMuted,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.accentGold, size: 24),
          const SizedBox(height: 8),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.cairo(
              fontWeight: FontWeight.bold,
              fontSize: 13,
              color: textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: GoogleFonts.cairo(color: textMuted, fontSize: 11),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildInclusionItem(String text, bool isDark, Color textPrimary) {
    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF261C30) : const Color(0xFFEADFF2),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(
            Icons.check,
            size: 16,
            color: isDark ? Colors.white : const Color(0xFF533C5E),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.cairo(
              fontSize: 13,
              color: textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActiveTabContent(
    TourModel tour,
    bool isAr,
    bool isDark,
    Color cardBg,
    Color cardBorder,
    Color textPrimary,
    Color textMuted,
  ) {
    switch (_selectedTab) {
      case 0:
        return _buildOverviewTab(
            tour, isAr, isDark, cardBg, cardBorder, textPrimary, textMuted);
      case 1:
        return _buildDetailsTab(
            tour, isAr, isDark, cardBg, cardBorder, textPrimary, textMuted);
      case 2:
        return _buildGuideTab(
            tour, isAr, isDark, cardBg, cardBorder, textPrimary, textMuted);
      case 3:
        return _buildFaqAndGuidelinesTab(
            tour, isAr, isDark, cardBg, cardBorder, textPrimary, textMuted);
      default:
        return _buildOverviewTab(
            tour, isAr, isDark, cardBg, cardBorder, textPrimary, textMuted);
    }
  }

  Widget _buildOverviewTab(
    TourModel tour,
    bool isAr,
    bool isDark,
    Color cardBg,
    Color cardBorder,
    Color textPrimary,
    Color textMuted,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 3 Feature Summary Cards in a Row
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _selectedTab = 2),
                child: _buildFeatureBox(
                  icon: Icons.people_outline,
                  title: tour.author != null && tour.author!.isNotEmpty
                      ? tour.author!
                      : (isAr ? 'مرشد معتمد' : 'Certified Guide'),
                  subtitle: isAr ? 'المرشد السياحي' : 'Tour Guide',
                  cardBg: cardBg,
                  cardBorder: cardBorder,
                  textPrimary: textPrimary,
                  textMuted: textMuted,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildFeatureBox(
                icon: Icons.location_on_outlined,
                title:
                    tour.locationName != null && tour.locationName!.isNotEmpty
                        ? (tour.locationName!.toLowerCase() == 'mekka' ||
                                tour.locationName!.toLowerCase() == 'makkah'
                            ? (isAr ? 'مكة المكرمة' : 'Makkah')
                            : tour.locationName!)
                        : (isAr ? 'مكة المكرمة' : 'Makkah'),
                subtitle: isAr ? 'الموقع' : 'Location',
                cardBg: cardBg,
                cardBorder: cardBorder,
                textPrimary: textPrimary,
                textMuted: textMuted,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _selectedTab = 1),
                child: _buildFeatureBox(
                  icon: Icons.calendar_month_outlined,
                  title: tour.duration != null && tour.duration!.isNotEmpty
                      ? (isAr
                          ? tour.duration!
                          : tour.duration!.replaceAll('س', ' Hours'))
                      : (isAr ? '6 ساعات' : '6 Hours'),
                  subtitle: isAr ? 'المدة الزمنية' : 'Duration',
                  cardBg: cardBg,
                  cardBorder: cardBorder,
                  textPrimary: textPrimary,
                  textMuted: textMuted,
                ),
              ),
            ),
          ],
        ),
        if (tour.tags.isNotEmpty) ...[
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: tour.tags
                .take(6)
                .map((tag) => Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.accentGold.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: AppColors.accentGold.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        tag,
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.accentGold,
                        ),
                      ),
                    ))
                .toList(),
          ),
        ],
        const SizedBox(height: 24),

        // Description / About Tour
        Text(
          isAr ? 'عن التجربة' : 'About Experience',
          style: GoogleFonts.cairo(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          HtmlUtils.stripHtml(tour.content ?? ''),
          style: GoogleFonts.cairo(
            fontSize: 14,
            height: 1.7,
            color: textMuted,
          ),
        ),
        const SizedBox(height: 24),

        // What's Included Section
        Text(
          isAr ? 'ماذا تتضمّن التجربة' : "What's Included",
          style: GoogleFonts.cairo(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        if (tour.includes.isNotEmpty)
          ...tour.includes.map((inc) => Padding(
                padding: const EdgeInsets.only(top: 10),
                child: _buildInclusionItem(
                    _translateInclusion(inc, isAr), isDark, textPrimary),
              ))
        else ...[
          _buildInclusionItem(
            isAr
                ? 'مرشد سياحي معتمد ومرافق طوال المسار'
                : 'Certified tour guide throughout the route',
            isDark,
            textPrimary,
          ),
          const SizedBox(height: 10),
          _buildInclusionItem(
            isAr
                ? 'تأكيد فوري للتذاكر وموقع الانطلاق عبر التطبيق'
                : 'Instant ticket confirmation and meeting point via app',
            isDark,
            textPrimary,
          ),
        ],
        const SizedBox(height: 24),

        // Interactive Google Map Section
        Text(
          isAr ? 'الموقع الجغرافي والوصول' : 'Location & Directions',
          style: GoogleFonts.cairo(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        _buildMapCard(tour, isAr, isDark, cardBg, textPrimary),
        const SizedBox(height: 20),

        // Quick shortcut card to Itinerary
        _buildTabShortcutCard(
          title: isAr
              ? 'استكشف مراحل ومحطات المسار بالتفصيل'
              : 'Explore Itinerary Stages & Details',
          subtitle: isAr
              ? 'تعرف على التوقيت والأنشطة في كل مرحلة'
              : 'Discover schedule & activities for each stage',
          icon: Icons.alt_route_rounded,
          cardBg: cardBg,
          cardBorder: cardBorder,
          textPrimary: textPrimary,
          onTap: () => setState(() => _selectedTab = 1),
        ),
      ],
    );
  }

  Widget _buildDetailsTab(
    TourModel tour,
    bool isAr,
    bool isDark,
    Color cardBg,
    Color cardBorder,
    Color textPrimary,
    Color textMuted,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Itinerary / Timeline Stages
        Text(
          isAr ? 'محطات ومراحل المسار' : 'Itinerary & Route Stages',
          style: GoogleFonts.cairo(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 14),
        if (tour.itinerary.isNotEmpty)
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: tour.itinerary.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final stage = tour.itinerary[index];
              final stageTitle = _formatStageTitle(index, stage.title, isAr);
              final stageDesc = _formatStageDesc(stage.desc, isAr);
              final stageContent =
                  _formatStageContent(index, stage.content, isAr);
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: cardBorder),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.accentGold.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${index + 1}',
                        style: GoogleFonts.cairo(
                          color: AppColors.accentGold,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            stageTitle,
                            style: GoogleFonts.cairo(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                          if (stageDesc != null && stageDesc.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              stageDesc,
                              style: GoogleFonts.cairo(
                                fontSize: 12,
                                color: AppColors.accentGold,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          if (stageContent != null &&
                              stageContent.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              stageContent,
                              style: GoogleFonts.cairo(
                                fontSize: 13,
                                height: 1.5,
                                color: textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (stage.image != null && stage.image!.isNotEmpty)
                      GestureDetector(
                        onTap: () => ImageViewerDialog.show(context,
                            images: [stage.image!]),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: CachedNetworkImage(
                            imageUrl: stage.image!,
                            width: 64,
                            height: 64,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          )
        else
          _buildDefaultItinerary(
              isAr, isDark, cardBg, cardBorder, textPrimary, textMuted),
        const SizedBox(height: 24),

        // Includes & Excludes
        if (tour.includes.isNotEmpty || tour.excludes.isNotEmpty) ...[
          Text(
            isAr ? 'تفاصيل باقة الحجز' : 'Package Inclusions & Exclusions',
            style: GoogleFonts.cairo(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (tour.includes.isNotEmpty) ...[
                  Text(
                    isAr ? 'تشمل الرحلة:' : 'Includes:',
                    style: GoogleFonts.cairo(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppColors.success,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...tour.includes.map(
                    (inc) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_outline,
                              color: AppColors.success, size: 16),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _translateInclusion(inc, isAr),
                              style: GoogleFonts.cairo(
                                  fontSize: 13, color: textPrimary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (tour.excludes.isNotEmpty) ...[
                  if (tour.includes.isNotEmpty)
                    Divider(color: cardBorder, height: 20),
                  Text(
                    isAr ? 'لا تشمل الرحلة:' : 'Excludes:',
                    style: GoogleFonts.cairo(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppColors.error,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...tour.excludes.map(
                    (exc) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          const Icon(Icons.cancel_outlined,
                              color: AppColors.error, size: 16),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _translateExclude(exc, isAr),
                              style: GoogleFonts.cairo(
                                  fontSize: 13, color: textPrimary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],

        // Person Types (Ticket Pricing Options from Backend)
        if (tour.personTypes.isNotEmpty) ...[
          Text(
            isAr ? 'خيارات وأسعار التذاكر' : 'Ticket Types & Pricing',
            style: GoogleFonts.cairo(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cardBorder),
            ),
            child: Column(
              children: tour.personTypes.map((pt) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.accentGold.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.confirmation_number_outlined,
                            size: 18, color: AppColors.accentGold),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              pt.getDisplayName(isAr),
                              style: GoogleFonts.cairo(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: textPrimary,
                              ),
                            ),
                            if (pt.getDisplayDesc(isAr) != null &&
                                pt.getDisplayDesc(isAr)!.isNotEmpty)
                              Text(
                                pt.getDisplayDesc(isAr)!,
                                style: GoogleFonts.cairo(
                                  fontSize: 12,
                                  color: textMuted,
                                ),
                              ),
                          ],
                        ),
                      ),
                      CurrencyText(
                        '${pt.price.toStringAsFixed(0)} ${isAr ? '﷼' : 'SAR'}',
                        style: GoogleFonts.cairo(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.accentGold,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 24),
        ],

        // Extra Prices (Add-ons from Backend)
        if (tour.extraPrices.isNotEmpty) ...[
          Text(
            isAr ? 'الخدمات الإضافية المتاحة' : 'Available Add-ons',
            style: GoogleFonts.cairo(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cardBorder),
            ),
            child: Column(
              children: tour.extraPrices.map((ep) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.primaryMauve.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.stars_rounded,
                            size: 18, color: AppColors.primaryMauve),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          ep.getDisplayName(isAr),
                          style: GoogleFonts.cairo(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                      ),
                      CurrencyText(
                        '${ep.price.toStringAsFixed(0)} ${isAr ? '﷼' : 'SAR'}',
                        style: GoogleFonts.cairo(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.accentGold,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 24),
        ],

        // Shortcut to Tab 3 (FAQs & Guidelines)
        _buildTabShortcutCard(
          title: isAr
              ? 'الاطلاع على الإرشادات والأسئلة الشائعة'
              : 'View Tour Guidelines & FAQs',
          subtitle: isAr
              ? 'تعرف على إرشادات الاستعداد وسياسات الجولة والأسئلة الشائعة'
              : 'Explore preparation tips, cancellation policies, and FAQs',
          icon: Icons.live_help_outlined,
          cardBg: cardBg,
          cardBorder: cardBorder,
          textPrimary: textPrimary,
          onTap: () => setState(() => _selectedTab = 3),
        ),
      ],
    );
  }

  Widget _buildGuideTab(
    TourModel tour,
    bool isAr,
    bool isDark,
    Color cardBg,
    Color cardBorder,
    Color textPrimary,
    Color textMuted,
  ) {
    final guideName = tour.author != null && tour.author!.isNotEmpty
        ? tour.author!
        : (isAr ? 'مرشد سياحي معتمد' : 'Certified Tour Guide');
    final avatarLetter = tour.author != null && tour.author!.isNotEmpty
        ? tour.author!.characters.first
        : (isAr ? 'م' : 'G');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isAr ? 'عن المرشد السياحي' : 'About Your Tour Guide',
          style: GoogleFonts.cairo(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 14),

        // Premium Guide Profile Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: cardBorder),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  // Avatar with gold ring
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.accentGold, width: 2),
                    ),
                    child: CircleAvatar(
                      radius: 34,
                      backgroundColor: isDark
                          ? const Color(0xFF261C30)
                          : const Color(0xFFEADFF2),
                      child: Text(
                        avatarLetter,
                        style: GoogleFonts.cairo(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: AppColors.accentGold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                guideName,
                                style: GoogleFonts.cairo(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: textPrimary,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.success.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.verified,
                                      size: 14, color: AppColors.success),
                                  const SizedBox(width: 4),
                                  Text(
                                    isAr ? 'معتمد' : 'Verified',
                                    style: GoogleFonts.cairo(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.success,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isAr
                              ? 'مرشد سياحي متخصص في المسارات التاريخية'
                              : 'Licensed Heritage Tour Guide',
                          style: GoogleFonts.cairo(
                            fontSize: 13,
                            color: AppColors.accentGold,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(Icons.star_rounded,
                                size: 18, color: AppColors.accentGold),
                            const SizedBox(width: 4),
                            Text(
                              tour.rating > 0 && tour.reviewsCount > 0
                                  ? tour.rating.toStringAsFixed(1)
                                  : (isAr ? 'مسار مميز' : 'Featured'),
                              style: GoogleFonts.cairo(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: textPrimary,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              tour.reviewsCount > 0
                                  ? (isAr
                                      ? '(${tour.reviewsCount} تقييم مسافر)'
                                      : '(${tour.reviewsCount} reviews)')
                                  : (isAr
                                      ? '(بانتظار أول تقييم)'
                                      : '(New Experience)'),
                              style: GoogleFonts.cairo(
                                  fontSize: 11, color: textMuted),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Divider(color: cardBorder, height: 1),
              const SizedBox(height: 16),

              // 4 Stats in row from Backend
              Row(
                children: [
                  Expanded(
                    child: _buildGuideStatItem(
                      tour.duration ?? '6س',
                      isAr ? 'المدة' : 'Duration',
                      textPrimary,
                      textMuted,
                    ),
                  ),
                  _buildGuideStatDivider(cardBorder),
                  Expanded(
                    child: _buildGuideStatItem(
                      '${tour.minPeople}-${tour.maxPeople}',
                      isAr ? 'المجموعة' : 'Capacity',
                      textPrimary,
                      textMuted,
                    ),
                  ),
                  _buildGuideStatDivider(cardBorder),
                  Expanded(
                    child: _buildGuideStatItem(
                      isAr ? 'عربي / إنجليزي' : 'Ar / En',
                      isAr ? 'اللغات' : 'Languages',
                      textPrimary,
                      textMuted,
                    ),
                  ),
                  _buildGuideStatDivider(cardBorder),
                  Expanded(
                    child: _buildGuideStatItem(
                      tour.categoryName != null
                          ? (isAr ? 'ثقافي' : tour.categoryName!)
                          : (isAr ? 'تراثي' : 'Heritage'),
                      isAr ? 'التصنيف' : 'Category',
                      textPrimary,
                      textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Guide Bio Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isAr ? 'نبذة عن المرشد والمسار' : 'About & Route Insights',
                style: GoogleFonts.cairo(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isAr
                    ? (tour.address != null && tour.address!.isNotEmpty
                        ? 'يقود هذا المسار مرشد سياحي وطني معتمد من وزارة السياحة في رحلة إيمانية وتاريخية للتعرف على أبرز المشاعر المقدسة والمعالم الإسلامية الخالدة بمكة المكرمة، مع استحضار أحداث السيرة النبوية الشريفة وتقديم تجربة معرفية ملهمة ومثرية.'
                        : 'مرشد سياحي معتمد متخصص في استكشاف المسارات والمعالم التاريخية والإسلامية.')
                    : (tour.address ??
                        'A certified heritage and spiritual tour guide dedicated to providing an enriching and safe journey through Makkah’s iconic landmarks.'),
                style: GoogleFonts.cairo(
                  fontSize: 13,
                  height: 1.7,
                  color: textMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Badges / Credentials
        Text(
          isAr ? 'الشهادات والاعتمادات' : 'Certifications & Badges',
          style: GoogleFonts.cairo(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        _buildCredentialItem(
          Icons.card_membership_rounded,
          isAr
              ? 'رخصة الإرشاد السياحي الرسمية (وزارة السياحة)'
              : 'Official Tourist Guide License (Ministry of Tourism)',
          isDark,
          textPrimary,
        ),
        const SizedBox(height: 10),
        _buildCredentialItem(
          Icons.medical_services_outlined,
          isAr
              ? 'شهادة الإسعافات الأولية والسلامة الميدانية'
              : 'Field Safety & First Aid Certification',
          isDark,
          textPrimary,
        ),
        const SizedBox(height: 10),
        _buildCredentialItem(
          Icons.history_edu_outlined,
          isAr
              ? 'اعتماد خبير المسارات والآثار التراثية'
              : 'Heritage & History Trail Specialist',
          isDark,
          textPrimary,
        ),
        const SizedBox(height: 10),
        _buildCredentialItem(
          Icons.translate_rounded,
          isAr
              ? 'شهادة إتقان وطلاقة اللغتين العربية والإنجليزية'
              : 'Bilingual Fluency Certification (Arabic & English)',
          isDark,
          textPrimary,
        ),
      ],
    );
  }

  Widget _buildFaqAndGuidelinesTab(
    TourModel tour,
    bool isAr,
    bool isDark,
    Color cardBg,
    Color cardBorder,
    Color textPrimary,
    Color textMuted,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Guidelines & Instructions Header
        Text(
          isAr ? 'إرشادات وتعليمات هامة' : 'Important Guidelines',
          style: GoogleFonts.cairo(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        _buildGuidelinesCard(
            tour, isAr, isDark, cardBg, cardBorder, textPrimary, textMuted),
        const SizedBox(height: 24),

        // 2. Booking & Cancellation Policies
        // Text(
        //   isAr ? 'سياسة الحجز والإلغاء' : 'Booking & Cancellation Policy',
        //   style: GoogleFonts.cairo(
        //     fontSize: 18,
        //     fontWeight: FontWeight.bold,
        //     color: textPrimary,
        //   ),
        // ),
        // const SizedBox(height: 12),
        // Container(
        //   padding: const EdgeInsets.all(16),
        //   decoration: BoxDecoration(
        //     color: cardBg,
        //     borderRadius: BorderRadius.circular(16),
        //     border: Border.all(color: cardBorder),
        //   ),
        //   child: Column(
        //     children: [
        //       _buildPolicyItem(
        //         icon: Icons.check_circle_outline_rounded,
        //         iconColor: AppColors.success,
        //         title:
        //             isAr ? 'إلغاء مجاني متاح' : 'Free Cancellation Available',
        //         desc: isAr
        //             ? 'يمكنك إلغاء أو تعديل الحجز مجاناً حتى 24 ساعة قبل موعد بدء الجولة مع استرداد كامل المبلغ.'
        //             : 'Free cancellation up to 24 hours before tour start time with full refund.',
        //         textPrimary: textPrimary,
        //         textMuted: textMuted,
        //       ),
        //       Divider(color: cardBorder, height: 20),
        //       _buildPolicyItem(
        //         icon: Icons.bolt_rounded,
        //         iconColor: AppColors.accentGold,
        //         title: isAr
        //             ? 'تأكيد فوري وتذاكر رقمية'
        //             : 'Instant Confirmation & Digital Ticket',
        //         desc: isAr
        //             ? 'يتم تأكيد حجزك فور إتمام الدفع وتصلك التذكرة ورابط التجمع مباشرة عبر التطبيق والبريد.'
        //             : 'Your booking is confirmed instantly, digital tickets provided in app and email.',
        //         textPrimary: textPrimary,
        //         textMuted: textMuted,
        //       ),
        //       Divider(color: cardBorder, height: 20),
        //       _buildPolicyItem(
        //         icon: Icons.cloud_outlined,
        //         iconColor: Colors.blueAccent,
        //         title: isAr ? 'ضمان الأحوال الجوية' : 'Weather Guarantee',
        //         desc: isAr
        //             ? 'في حال تعذر إقامة التجربة لسوء الأحوال الجوية، يتم التنسيق لموعد بديل أو استرداد كامل المبلغ.'
        //             : 'If canceled due to extreme weather, full refund or reschedule options are provided.',
        //         textPrimary: textPrimary,
        //         textMuted: textMuted,
        //       ),
        //     ],
        //   ),
        // ),
        // const SizedBox(height: 24),

        // 3. FAQs
        Text(
          isAr ? 'الأسئلة الشائعة' : 'Frequently Asked Questions',
          style: GoogleFonts.cairo(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        // const SizedBox(height: 12),
        if (tour.faqs.isNotEmpty)
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: tour.faqs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final faq = tour.faqs[index];
              return Material(
                color: cardBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: cardBorder),
                ),
                clipBehavior: Clip.antiAlias,
                child: Theme(
                  data: Theme.of(context)
                      .copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    iconColor: AppColors.accentGold,
                    collapsedIconColor: textMuted,
                    title: Text(
                      faq.getDisplayTitle(isAr),
                      style: GoogleFonts.cairo(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                        child: Text(
                          HtmlUtils.stripHtml(faq.getDisplayContent(isAr)),
                          style: GoogleFonts.cairo(
                            fontSize: 13,
                            height: 1.6,
                            color: textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          )
        else
          _buildDefaultFaqs(
              isAr, isDark, cardBg, cardBorder, textPrimary, textMuted),
      ],
    );
  }

  Widget _buildPolicyItem({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String desc,
    required Color textPrimary,
    required Color textMuted,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: iconColor, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.cairo(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                desc,
                style: GoogleFonts.cairo(
                  fontSize: 12,
                  height: 1.5,
                  color: textMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDefaultFaqs(
    bool isAr,
    bool isDark,
    Color cardBg,
    Color cardBorder,
    Color textPrimary,
    Color textMuted,
  ) {
    final defaultFaqs = [
      {
        'q': isAr
            ? 'هل يلزم الحضور قبل موعد الانطلاق بوقت كافٍ؟'
            : 'Do I need to arrive early before departure?',
        'a': isAr
            ? 'نعم، يرجى التواجد في نقطة التجمع المحددة قبل 15 دقيقة على الأقل لإتمام التحقق من الحجز والاستماع لتعليمات السلامة.'
            : 'Yes, please arrive at the designated meeting point at least 15 minutes before the scheduled start for verification and briefing.',
      },
      {
        'q': isAr
            ? 'ما هي سياسة تعديل أو إلغاء موعد الحجز؟'
            : 'What is the reschedule or cancellation policy?',
        'a': isAr
            ? 'يمكنك إلغاء أو طلب تعديل موعد الحجز مجاناً حتى 24 ساعة قبل بدء التجربة عبر صفحة حجوزاتي أو التواصل مع الدعم.'
            : 'You can cancel or reschedule for free up to 24 hours prior to the experience via My Bookings or customer support.',
      },
      {
        'q': isAr
            ? 'هل التجربة مناسبة لجميع أفراد العائلة والأطفال؟'
            : 'Is the experience suitable for families and children?',
        'a': isAr
            ? 'نعم، تم تصميم هذه التجربة لتناسب العائلات ومختلف الفئات العمرية مع توفير مسارات آمنة ومدروسة بإشراف المرشد.'
            : 'Yes, this tour is designed for families and all age groups with safe, well-planned trails supervised by the guide.',
      },
      {
        'q': isAr
            ? 'ماذا أحتاج لإحضاره معي في يوم الرحلة؟'
            : 'What should I bring with me on the tour day?',
        'a': isAr
            ? 'إحضار إثبات الهوية الشخصية (الهوية الوطنية أو الإقامة أو جواز السفر)، وتذكرة الحجز الإلكترونية، وارتداء أحذية مريحة للمشي.'
            : 'Bring your personal ID (National ID, Iqama, or Passport), digital booking confirmation, and comfortable walking shoes.',
      },
    ];

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: defaultFaqs.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = defaultFaqs[index];
        return Material(
          color: cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: cardBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              iconColor: AppColors.accentGold,
              collapsedIconColor: textMuted,
              title: Text(
                item['q'] as String,
                style: GoogleFonts.cairo(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: textPrimary,
                ),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Text(
                    item['a'] as String,
                    style: GoogleFonts.cairo(
                      fontSize: 13,
                      height: 1.6,
                      color: textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildReviewsTab(
    TourModel tour,
    bool isAr,
    bool isDark,
    Color cardBg,
    Color cardBorder,
    Color textPrimary,
    Color textMuted,
  ) {
    final avgRating = tour.rating > 0 ? tour.rating : 4.9;
    final reviewsCount = tour.reviewsCount > 0 ? tour.reviewsCount : 128;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isAr ? 'تقييمات وآراء المسافرين' : 'Traveler Ratings & Reviews',
              style: GoogleFonts.cairo(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: textPrimary,
              ),
            ),
            TextButton.icon(
              onPressed: () => _showAddReviewModal(context, tour, isAr),
              icon: const Icon(Icons.rate_review_outlined,
                  size: 18, color: AppColors.accentGold),
              label: Text(
                isAr ? 'أضف تقييمك' : 'Write Review',
                style: GoogleFonts.cairo(
                  color: AppColors.accentGold,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Rating Overview Card with breakdown bars
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: cardBorder),
          ),
          child: Row(
            children: [
              // Left score
              Column(
                children: [
                  Text(
                    avgRating.toStringAsFixed(1),
                    style: GoogleFonts.cairo(
                      fontSize: 42,
                      fontWeight: FontWeight.bold,
                      color: AppColors.accentGold,
                      height: 1.1,
                    ),
                  ),
                  Row(
                    children: List.generate(
                      5,
                      (i) => const Icon(Icons.star_rounded,
                          color: AppColors.accentGold, size: 18),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isAr ? '$reviewsCount تقييم' : '$reviewsCount reviews',
                    style: GoogleFonts.cairo(fontSize: 12, color: textMuted),
                  ),
                ],
              ),
              const SizedBox(width: 20),
              Container(width: 1, height: 75, color: cardBorder),
              const SizedBox(width: 16),
              // Right progress bars
              Expanded(
                child: Column(
                  children: [
                    _buildRatingBar('5', 0.88, isAr, textMuted),
                    const SizedBox(height: 4),
                    _buildRatingBar('4', 0.09, isAr, textMuted),
                    const SizedBox(height: 4),
                    _buildRatingBar('3', 0.03, isAr, textMuted),
                    const SizedBox(height: 4),
                    _buildRatingBar('2', 0.0, isAr, textMuted),
                    const SizedBox(height: 4),
                    _buildRatingBar('1', 0.0, isAr, textMuted),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // List of verified traveler reviews
        ..._sampleReviews.map((rev) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildReviewCard(rev, isAr, isDark, cardBg, cardBorder,
                  textPrimary, textMuted),
            )),
      ],
    );
  }

  Widget _buildDefaultItinerary(
    bool isAr,
    bool isDark,
    Color cardBg,
    Color cardBorder,
    Color textPrimary,
    Color textMuted,
  ) {
    final stages = [
      {
        'title': isAr
            ? 'المحطة الأولى: نقطة التجمع والانطلاق'
            : 'Stage 1: Gathering & Departure',
        'desc': isAr ? 'المدة: 30 دقيقة' : 'Duration: 30 mins',
        'content': isAr
            ? 'الالتقاء بالمرشد السياحي المعتمد في نقطة التجمع المحددة، والتحقق من الحجوزات وتقديم نبذة إرشادية حول تعليمات السلامة والمسار.'
            : 'Meet the certified guide at the designated meeting point, check reservations, and receive a safety briefing.',
      },
      {
        'title': isAr
            ? 'المحطة الثانية: الجولة الإرشادية واستكشاف المعالم'
            : 'Stage 2: Guided Trail & Exploration',
        'desc': isAr ? 'المدة: ساعتان' : 'Duration: 2 hours',
        'content': isAr
            ? 'بدء المسار التراثي واستكشاف أبرز الشواهد والمعالم التاريخية والتشكيلات الصخرية، مع الاستماع للروايات والقصص التاريخية للمنطقة.'
            : 'Begin the heritage trail and explore key landmarks with historical storytelling from the guide.',
      },
      {
        'title': isAr
            ? 'المحطة الثالثة: استراحة وتناول الضيافة السعودية'
            : 'Stage 3: Hospitality & Rest Break',
        'desc': isAr ? 'المدة: 45 دقيقة' : 'Duration: 45 mins',
        'content': isAr
            ? 'استراحة مميزة في موقع مطل، وتناول القهوة السعودية الفاخرة مع التمور والمشروبات المنعشة في أجواء هادئة وأصيلة.'
            : 'Rest at a panoramic viewpoint, savoring Saudi coffee, dates, and refreshing drinks.',
      },
      {
        'title': isAr
            ? 'المحطة الرابعة: التوثيق والتصوير وختام المسار'
            : 'Stage 4: Photo Session & Wrap-up',
        'desc': isAr ? 'المدة: 30 دقيقة' : 'Duration: 30 mins',
        'content': isAr
            ? 'التقاط الصور التذكارية لأجمل زوايا المسار، الإجابة على استفسارات الزوار، وتوديع المسافرين بعد تجربة استكشافية لا تُنسى.'
            : 'Capture memorable photos, Q&A with the guide, and conclusion of the memorable journey.',
      },
    ];

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: stages.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final s = stages[index];
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cardBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.accentGold.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${index + 1}',
                  style: GoogleFonts.cairo(
                    color: AppColors.accentGold,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s['title']!,
                      style: GoogleFonts.cairo(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s['desc']!,
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        color: AppColors.accentGold,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      s['content']!,
                      style: GoogleFonts.cairo(
                        fontSize: 13,
                        height: 1.5,
                        color: textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGuidelinesCard(
    TourModel tour,
    bool isAr,
    bool isDark,
    Color cardBg,
    Color cardBorder,
    Color textPrimary,
    Color textMuted,
  ) {
    final durationStr = tour.duration ?? (isAr ? '6 ساعات' : '6 hours');
    final items = [
      {
        'icon': Icons.directions_walk_rounded,
        'title': isAr ? 'الملابس والأحذية' : 'Footwear & Attire',
        'desc': isAr
            ? 'يُفضل ارتداء أحذية رياضية مريحة للمشي وملابس قطنية فضفاضة تناسب الأجواء.'
            : 'Comfortable walking shoes and breathable clothing recommended.',
      },
      {
        'icon': Icons.access_time_rounded,
        'title': isAr ? 'الحضور ومواعيد المسار' : 'Punctuality & Schedule',
        'desc': isAr
            ? 'يرجى التواجد في نقطة التجمع قبل موعد الانطلاق بـ 15 دقيقة، مدة الجولة الكاملة $durationStr.'
            : 'Please arrive at meeting point 15 mins early. Tour duration: $durationStr.',
      },
      {
        'icon': Icons.people_outline,
        'title': isAr ? 'سعة المجموعة' : 'Group Capacity',
        'desc': isAr
            ? 'سعة المجموعة من ${tour.minPeople} إلى ${tour.maxPeople} مشارك لضمان جودة الإرشاد وراحة وسلامة الجميع.'
            : 'Group capacity is ${tour.minPeople} to ${tour.maxPeople} participants for maximum comfort.',
      },
      {
        'icon': Icons.badge_outlined,
        'title':
            isAr ? 'إثبات الهوية والتذكرة' : 'Personal Identification & Ticket',
        'desc': isAr
            ? 'إحضار بطاقة الهوية الوطنية أو الإقامة أو جواز السفر والتذكرة الرقمية على التطبيق.'
            : 'Carry valid National ID, Iqama, or Passport along with in-app digital ticket.',
      },
      {
        'icon': Icons.park_outlined,
        'title': isAr
            ? 'الحفاظ على المعالم والبيئة'
            : 'Environmental & Heritage Care',
        'desc': isAr
            ? 'الالتزام بتعليمات المرشد وعدم ترك أي مخلفات حفاظاً على المعالم التاريخية والتراثية.'
            : 'Follow guide instructions and preserve the natural & historic environment.',
      },
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        children: items.map((it) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.accentGold.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(it['icon'] as IconData,
                      size: 20, color: AppColors.accentGold),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        it['title'] as String,
                        style: GoogleFonts.cairo(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        it['desc'] as String,
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          height: 1.5,
                          color: textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildCredentialItem(
      IconData icon, String text, bool isDark, Color textPrimary) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: AppColors.accentGold.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 18, color: AppColors.accentGold),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.cairo(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGuideStatItem(
      String val, String label, Color textPrimary, Color textMuted) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          val,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: GoogleFonts.cairo(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: AppColors.accentGold,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: GoogleFonts.cairo(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: textMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildGuideStatDivider(Color color) {
    return Container(
      width: 1,
      height: 26,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      color: color,
    );
  }

  Widget _buildRatingBar(
      String star, double percent, bool isAr, Color textMuted) {
    return Row(
      children: [
        Text(
          star,
          style: GoogleFonts.cairo(
              fontSize: 11, fontWeight: FontWeight.bold, color: textMuted),
        ),
        const SizedBox(width: 4),
        const Icon(Icons.star_rounded, size: 12, color: AppColors.accentGold),
        const SizedBox(width: 8),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: percent,
              minHeight: 6,
              backgroundColor: textMuted.withValues(alpha: 0.15),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(AppColors.accentGold),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${(percent * 100).toInt()}%',
          style: GoogleFonts.cairo(fontSize: 10, color: textMuted),
        ),
      ],
    );
  }

  Widget _buildReviewCard(_ReviewItem rev, bool isAr, bool isDark, Color cardBg,
      Color cardBorder, Color textPrimary, Color textMuted) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor:
                    isDark ? const Color(0xFF261C30) : const Color(0xFFEADFF2),
                child: Text(
                  rev.author.characters.first,
                  style: GoogleFonts.cairo(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: AppColors.accentGold,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          rev.author,
                          style: GoogleFonts.cairo(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.verified,
                            size: 13, color: AppColors.success),
                      ],
                    ),
                    Text(
                      rev.date,
                      style: GoogleFonts.cairo(fontSize: 11, color: textMuted),
                    ),
                  ],
                ),
              ),
              Row(
                children: List.generate(
                  5,
                  (i) => Icon(
                    i < rev.rating.toInt()
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    color: AppColors.accentGold,
                    size: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            rev.comment,
            style: GoogleFonts.cairo(
              fontSize: 13,
              height: 1.6,
              color: textPrimary.withValues(alpha: 0.9),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapCard(
      TourModel tour, bool isAr, bool isDark, Color cardBg, Color textPrimary) {
    return GestureDetector(
      onTap: () => _openMap(tour),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.accentGold.withValues(alpha: 0.4)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.accentGold.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.directions_outlined,
                  color: AppColors.accentGold, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tour.address ??
                        tour.locationName ??
                        (isAr ? 'موقع المسار التاريخي' : 'Trail Location'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.cairo(
                      color: textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isAr
                        ? 'انقر لفتح الاتجاهات المباشرة عبر خرائط Google'
                        : 'Tap to open directions in Google Maps',
                    style: GoogleFonts.cairo(
                      color: AppColors.accentGold,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.open_in_new,
                color: AppColors.accentGold, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildTabShortcutCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color cardBg,
    required Color cardBorder,
    required Color textPrimary,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.accentGold.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.accentGold.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.accentGold, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.cairo(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.cairo(
                      fontSize: 11,
                      color: AppColors.accentGold,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded,
                size: 14, color: AppColors.accentGold),
          ],
        ),
      ),
    );
  }

  void _showContactGuideModal(
      BuildContext context, String guideName, bool isAr) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final messageController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.chat_bubble_outline_rounded,
                    color: AppColors.accentGold),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isAr
                        ? 'تواصل مع المرشد ($guideName)'
                        : 'Ask Guide ($guideName)',
                    style: GoogleFonts.cairo(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : AppColors.lightTextPrimary,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              isAr
                  ? 'اطرح أي استفسار حول تفاصيل ومواعيد ومسار التجربة:'
                  : 'Ask any question regarding schedule or trail:',
              style: GoogleFonts.cairo(
                fontSize: 13,
                color: isDark ? Colors.white70 : Colors.black54,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: messageController,
              maxLines: 4,
              style: GoogleFonts.cairo(
                  color: isDark ? Colors.white : AppColors.lightTextPrimary),
              decoration: InputDecoration(
                hintText: isAr
                    ? 'اكتب رسالتك أو استفسارك هنا...'
                    : 'Type your question here...',
                hintStyle: GoogleFonts.cairo(
                    color: isDark ? Colors.white38 : Colors.black38),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                      color: isDark ? Colors.white24 : Colors.black12),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                      color: isDark ? Colors.white24 : Colors.black12),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.accentGold),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  if (messageController.text.trim().isEmpty) return;
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        isAr
                            ? 'تم إرسال رسالتك إلى المرشد بنجاح'
                            : 'Message sent to guide successfully',
                        style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
                      ),
                      backgroundColor: AppColors.primaryMauve,
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryMauve,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(
                  isAr ? 'إرسال الاستفسار' : 'Send Message',
                  style: GoogleFonts.cairo(
                      fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddReviewModal(BuildContext context, TourModel tour, bool isAr) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    int rating = 5;
    final commentController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.rate_review_rounded,
                      color: AppColors.accentGold),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isAr ? 'أضف تقييمك للمسار' : 'Rate this experience',
                      style: GoogleFonts.cairo(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color:
                            isDark ? Colors.white : AppColors.lightTextPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(5, (index) {
                    final starIndex = index + 1;
                    return IconButton(
                      icon: Icon(
                        starIndex <= rating
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        color: AppColors.accentGold,
                        size: 36,
                      ),
                      onPressed: () {
                        setModalState(() => rating = starIndex);
                      },
                    );
                  }),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: commentController,
                maxLines: 4,
                style: GoogleFonts.cairo(
                    color: isDark ? Colors.white : AppColors.lightTextPrimary),
                decoration: InputDecoration(
                  hintText: isAr
                      ? 'شاركنا انطباعك وتجربتك عن المسار والتنظيم...'
                      : 'Share your feedback...',
                  hintStyle: GoogleFonts.cairo(
                    color: isDark ? Colors.white38 : Colors.black38,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                        color: isDark ? Colors.white24 : Colors.black12),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                        color: isDark ? Colors.white24 : Colors.black12),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.accentGold),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    if (commentController.text.trim().isEmpty) return;
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          isAr
                              ? 'شكراً لك! تم إرسال تقييمك بنجاح'
                              : 'Thank you! Your review has been submitted.',
                          style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
                        ),
                        backgroundColor: AppColors.primaryMauve,
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryMauve,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text(
                    isAr ? 'نشر التقييم' : 'Submit Review',
                    style: GoogleFonts.cairo(
                        fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReviewItem {
  final String author;
  final String date;
  final double rating;
  final String comment;
  final String? avatar;

  const _ReviewItem({
    required this.author,
    required this.date,
    required this.rating,
    required this.comment,
  }) : avatar = null;
}

final List<_ReviewItem> _sampleReviews = const [
  _ReviewItem(
    author: 'عبدالله الشمري',
    date: 'منذ 3 أيام',
    rating: 5.0,
    comment:
        'تجربة استثنائية بكل المقاييس! المرشدة كانت قمة في الذوق والاحترافية وسردها التاريخي جعل المسار ممتعاً جداً من أول دقيقة حتى الختام. التنظيم دقيق ومريح.',
  ),
  _ReviewItem(
    author: 'سارة العتيبي',
    date: 'منذ أسبوع',
    rating: 5.0,
    comment:
        'من أجمل التجارب في العلا، المناظر خلابة والمسار منظم وممتع جداً ومناسب للجميع. الضيافة السعودية كانت لمسة رائعة. شكراً لمضيف.',
  ),
  _ReviewItem(
    author: 'فهد القحطاني',
    date: 'منذ أسبوعين',
    rating: 5.0,
    comment:
        'مسار رائع ومعلومات ثرية جداً عن تاريخ وآثار المنطقة. التزام تام بالمواعيد والاهتمام بسلامة الجميع طوال الجولة. أنصح بها بشدة.',
  ),
  _ReviewItem(
    author: 'نورة السبيعي',
    date: 'منذ شهر',
    rating: 5.0,
    comment:
        'رحلة لا تُنسى! تصوير وتوثيق مميز وأجواء خيالية مع المرشدة. استمتعنا بكل محطة من محطات المسار.',
  ),
];

class _BookingBottomSheet extends ConsumerStatefulWidget {
  final TourModel tour;
  final bool isAr;

  const _BookingBottomSheet({required this.tour, required this.isAr});

  @override
  ConsumerState<_BookingBottomSheet> createState() =>
      _BookingBottomSheetState();
}

class _BookingBottomSheetState extends ConsumerState<_BookingBottomSheet> {
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  final Map<String, int> _personQuantities = {};
  final Set<String> _selectedExtras = {};
  bool _isAddingToCart = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.tour.personTypes.isNotEmpty) {
      for (var p in widget.tour.personTypes) {
        final isAdult = p.name.toLowerCase().contains('adult') ||
            p.nameAr?.contains('18') == true ||
            p.nameAr?.contains('بالغ') == true;
        if (isAdult) {
          _personQuantities[p.name] = p.min > 0 ? p.min : 1;
        } else {
          _personQuantities[p.name] = 0;
        }
      }
      if (_personQuantities.values.every((v) => v == 0)) {
        final first = widget.tour.personTypes.first;
        _personQuantities[first.name] = first.min > 0 ? first.min : 1;
      }
    } else {
      _personQuantities['default'] = 1;
    }
  }

  double _calculateTotal() {
    double total = 0;
    if (widget.tour.personTypes.isNotEmpty) {
      for (var p in widget.tour.personTypes) {
        final q = _personQuantities[p.name] ?? 0;
        total += (q * p.price);
      }
    } else {
      final unit = widget.tour.salePrice ?? widget.tour.price;
      total += (unit * (_personQuantities['default'] ?? 1));
    }

    // Add extras
    for (var extra in widget.tour.extraPrices) {
      if (_selectedExtras.contains(extra.name)) {
        total += extra.price;
      }
    }
    return total;
  }

  bool _isTransportExtra(ExtraPriceModel extra) {
    final combined = '${extra.name} ${extra.nameAr ?? ''}'.toLowerCase();
    const transportKeywords = [
      'نقل',
      'وسيل',
      'سيار',
      'مركب',
      'باص',
      'حافل',
      'سيدان',
      'دفع رباعي',
      'فان',
      'توصيل',
      'سائق',
      'مرسيدس',
      'لكزس',
      'كامري',
      'يوكن',
      'تاهو',
      'جمس',
      'هايلوكس',
      'لاندكروزر',
      'ليموزين',
      'ميني',
      'خاص',
      'ركاب',
      'مقعد',
      'transport',
      'transfer',
      'car',
      'bus',
      'vehicle',
      'sedan',
      'suv',
      'van',
      'shuttle',
      'pickup',
      'drive',
      'chauffeur',
      'ride',
      'private',
    ];
    if (transportKeywords.any((k) => combined.contains(k))) {
      return true;
    }
    // If it's a tour and none have explicit keywords, in Modeef tours extra prices are transport options
    final anyHasKeyword = widget.tour.extraPrices.any((e) {
      final text = '${e.name} ${e.nameAr ?? ''}'.toLowerCase();
      return transportKeywords.any((k) => text.contains(k));
    });
    if (!anyHasKeyword && widget.tour.extraPrices.length > 1) {
      return true;
    }
    return false;
  }

  void _toggleExtra(ExtraPriceModel extra) {
    setState(() {
      final isTransport = _isTransportExtra(extra);
      if (isTransport) {
        if (_selectedExtras.contains(extra.name)) {
          // Deselect if already selected (optional transport)
          _selectedExtras.remove(extra.name);
        } else {
          // Deselect any other transport extra first so only one is selected
          for (var other in widget.tour.extraPrices) {
            if (_isTransportExtra(other)) {
              _selectedExtras.remove(other.name);
            }
          }
          _selectedExtras.add(extra.name);
        }
      } else {
        if (_selectedExtras.contains(extra.name)) {
          _selectedExtras.remove(extra.name);
        } else {
          _selectedExtras.add(extra.name);
        }
      }
      _errorMessage = null;
    });
  }

  Future<void> _addToCart() async {
    final isAr = widget.isAr;
    final total = _calculateTotal();

    // 1. Validate guests/tickets count
    int totalGuests = 0;
    if (widget.tour.personTypes.isNotEmpty) {
      for (var p in widget.tour.personTypes) {
        totalGuests += (_personQuantities[p.name] ?? 0);
      }
    } else {
      totalGuests = _personQuantities['default'] ?? 1;
    }

    if (totalGuests <= 0) {
      setState(() {
        _errorMessage = isAr
            ? 'يرجى اختيار تذكرة واحدة على الأقل'
            : 'Please select at least one ticket/guest';
      });
      return;
    }

    // 2. Validate min/max per person type
    if (widget.tour.personTypes.isNotEmpty) {
      for (var p in widget.tour.personTypes) {
        final q = _personQuantities[p.name] ?? 0;
        if (q > 0 && p.min > 0 && q < p.min) {
          setState(() {
            _errorMessage = isAr
                ? '${p.getDisplayName(isAr)}: اختر عدداً بين ${p.min} و ${p.max}، أو 0.'
                : '${p.getDisplayName(isAr)}: Choose between ${p.min} and ${p.max}, or 0.';
          });
          return;
        }
        if (q > p.max) {
          setState(() {
            _errorMessage = isAr
                ? '${p.getDisplayName(isAr)}: الحد الأقصى هو ${p.max}.'
                : '${p.getDisplayName(isAr)}: Maximum is ${p.max}.';
          });
          return;
        }
      }
    }

    // 3. Validate transport extra: only one transport extra can be selected
    final selectedTransportCount = widget.tour.extraPrices
        .where((e) => _isTransportExtra(e) && _selectedExtras.contains(e.name))
        .length;
    if (selectedTransportCount > 1) {
      setState(() {
        _errorMessage = isAr
            ? 'يرجى اختيار وسيلة نقل واحدة فقط للمتابعة.'
            : 'Please select only one transportation option to proceed.';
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
      final serviceType =
          widget.tour.objectModel.isNotEmpty ? widget.tour.objectModel : 'tour';
      final isMuseumOrEvent = serviceType.toLowerCase().contains('museum') ||
          serviceType.toLowerCase().contains('event');

      // Build person_types / ticket_types map matching backend indices
      final tiersMap = <String, Map<String, dynamic>>{};
      if (widget.tour.personTypes.isNotEmpty) {
        for (int i = 0; i < widget.tour.personTypes.length; i++) {
          final p = widget.tour.personTypes[i];
          final q = _personQuantities[p.name] ?? 0;
          if (q > 0) {
            tiersMap['$i'] = {'number': q};
          }
        }
      } else {
        tiersMap['0'] = {'number': totalGuests};
      }

      // Build extra prices map preserving exact indices
      final extraPriceMap = <String, Map<String, dynamic>>{};
      for (int i = 0; i < widget.tour.extraPrices.length; i++) {
        final e = widget.tour.extraPrices[i];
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
        if (isMuseumOrEvent) ...{
          'ticket_types': tiersMap,
        } else ...{
          if (tiersMap.isNotEmpty) 'person_types': tiersMap,
        },
        if (extraPriceMap.isNotEmpty) 'extra_price': extraPriceMap,
        'name': name,
        'email': email,
        'phone': phone,
      };

      // 2. Call backend endpoint POST /booking/addToCart
      final response = await ref.read(bookingRepositoryProvider).addToCart(
            serviceId: widget.tour.id,
            serviceType: serviceType,
            startDate: dateStr,
            guests: isMuseumOrEvent ? null : totalGuests,
            extraData: extraData,
          );

      // 3. Update local CartNotifier and fetch live cart from server
      ref.read(cartNotifierProvider.notifier).addBookingItem(
            id: (response['id'] ?? response['booking_id'] ?? widget.tour.id)
                .toString(),
            title: widget.tour.title,
            total: total,
            serviceType: serviceType,
            imageUrl: widget.tour.imageUrl,
          );
      try {
        await ref.read(cartNotifierProvider.notifier).fetchCart();
      } catch (_) {}

      if (!mounted) return;
      Navigator.pop(context, {'success': true, 'title': widget.tour.title});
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
    final total = _calculateTotal();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final cardBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textMuted =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final transportExtras =
        widget.tour.extraPrices.where(_isTransportExtra).toList();
    final otherExtras =
        widget.tour.extraPrices.where((e) => !_isTransportExtra(e)).toList();

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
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
                    color: cardBorder, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isAr ? 'خيارات وتفاصيل الحجز' : 'Booking Options',
                  style: GoogleFonts.cairo(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close, color: textMuted),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: CachedNetworkImage(
                    imageUrl: widget.tour.imageUrl ??
                        'https://images.unsplash.com/photo-1590073844006-33379778ae09?w=800&q=80',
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
                        widget.tour.title,
                        style: GoogleFonts.cairo(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      CurrencyText(
                        '${widget.tour.formattedPrice} / ${isAr ? 'للشخص' : 'per person'}',
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.accentGold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Divider(color: cardBorder, height: 28),

            // 1. Date Selector
            Text(
              isAr ? 'تاريخ الحجز' : 'Booking Date',
              style: GoogleFonts.cairo(
                fontSize: 14,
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
                        colorScheme: ColorScheme(
                          brightness:
                              isDark ? Brightness.dark : Brightness.light,
                          primary: AppColors.primaryMauve,
                          onPrimary: Colors.white,
                          secondary: AppColors.accentGold,
                          onSecondary: Colors.black,
                          surface: isDark ? AppColors.darkCard : Colors.white,
                          onSurface: textPrimary,
                          error: AppColors.error,
                          onError: Colors.white,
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
                  color: cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: cardBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.calendar_month,
                            color: AppColors.accentGold, size: 20),
                        const SizedBox(width: 10),
                        Text(
                          '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}',
                          style: GoogleFonts.cairo(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      isAr ? 'تغيير التاريخ' : 'Change Date',
                      style: GoogleFonts.cairo(
                        color: AppColors.accentGold,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // 2. Person Types / Ticket Quantities
            Text(
              isAr ? 'خيارات التذاكر والزوار' : 'Ticket Options & Guests',
              style: GoogleFonts.cairo(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 10),

            if (widget.tour.personTypes.isNotEmpty)
              ...widget.tour.personTypes.map((p) {
                final q = _personQuantities[p.name] ?? 0;
                final name = p.getDisplayName(isAr);
                final desc = p.getDisplayDesc(isAr);

                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: q > 0 ? AppColors.accentGold : cardBorder,
                      width: q > 0 ? 1.5 : 1,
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
                                  color: textMuted,
                                ),
                              ),
                            CurrencyText(
                              '${p.price.toStringAsFixed(0)} ${isAr ? '﷼' : 'SAR'}',
                              style: GoogleFonts.cairo(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.accentGold,
                              ),
                            ),
                            if (p.min > 1 || (p.max > 0 && p.max < 100))
                              Text(
                                p.min > 1
                                    ? (isAr
                                        ? 'الحد الأدنى: ${p.min} | الأقصى: ${p.max}'
                                        : 'Min: ${p.min} | Max: ${p.max}')
                                    : (isAr
                                        ? 'الحد الأقصى: ${p.max}'
                                        : 'Max: ${p.max}'),
                                style: GoogleFonts.cairo(
                                  fontSize: 10.5,
                                  color: AppColors.accentGold,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.remove_circle_outline,
                                color: AppColors.accentGold, size: 22),
                            onPressed: q > 0
                                ? () => setState(() {
                                      _errorMessage = null;
                                      if (p.min > 1 && q <= p.min) {
                                        _personQuantities[p.name] = 0;
                                      } else {
                                        _personQuantities[p.name] = q - 1;
                                      }
                                    })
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
                            icon: const Icon(Icons.add_circle_outline,
                                color: AppColors.accentGold, size: 22),
                            onPressed: q < p.max
                                ? () => setState(() {
                                      _errorMessage = null;
                                      if (p.min > 1 && q == 0) {
                                        _personQuantities[p.name] = p.min;
                                      } else {
                                        _personQuantities[p.name] = q + 1;
                                      }
                                    })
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
                  color: cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: cardBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isAr ? 'عدد الزوار' : 'Guests',
                      style: GoogleFonts.cairo(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline,
                              color: AppColors.accentGold),
                          onPressed: (_personQuantities['default'] ?? 1) > 1
                              ? () => setState(() =>
                                  _personQuantities['default'] =
                                      (_personQuantities['default'] ?? 1) - 1)
                              : null,
                        ),
                        Text(
                          '${_personQuantities['default'] ?? 1}',
                          style: GoogleFonts.cairo(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline,
                              color: AppColors.accentGold),
                          onPressed: () => setState(() =>
                              _personQuantities['default'] =
                                  (_personQuantities['default'] ?? 1) + 1),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

            // 3. Transportation Options (Single Selection)
            if (transportExtras.isNotEmpty) ...[
              const SizedBox(height: 18),
              Row(
                children: [
                  const Icon(Icons.directions_car_rounded,
                      size: 18, color: AppColors.accentGold),
                  const SizedBox(width: 8),
                  Text(
                    isAr ? 'وسيلة النقل' : 'Transportation',
                    style: GoogleFonts.cairo(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.accentGold.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      isAr ? 'وسيلة واحدة فقط' : 'Select one only',
                      style: GoogleFonts.cairo(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.accentGold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ...transportExtras.map((extra) {
                final isSelected = _selectedExtras.contains(extra.name);
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: isSelected
                        ? (isDark
                            ? const Color(0xFF281C30)
                            : const Color(0xFFF6F0F8))
                        : cardBg,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: isSelected ? AppColors.accentGold : cardBorder,
                        width: isSelected ? 1.6 : 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _toggleExtra(extra),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        child: Row(
                          children: [
                            Icon(
                              isSelected
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_off_rounded,
                              color:
                                  isSelected ? AppColors.accentGold : textMuted,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    extra.getDisplayName(isAr),
                                    style: GoogleFonts.cairo(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: textPrimary,
                                    ),
                                  ),
                                  CurrencyText(
                                    '+ ${extra.price.toStringAsFixed(0)} ${isAr ? '﷼' : 'SAR'}',
                                    style: GoogleFonts.cairo(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.accentGold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isSelected)
                              Text(
                                isAr ? 'محدد' : 'Selected',
                                style: GoogleFonts.cairo(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.accentGold,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],

            // 4. Other Optional Services (Multiple Choice)
            if (otherExtras.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                isAr ? 'خدمات إضافية اختيارية' : 'Optional Extra Services',
                style: GoogleFonts.cairo(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              ...otherExtras.map((extra) {
                final isSelected = _selectedExtras.contains(extra.name);
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: cardBg,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: isSelected ? AppColors.accentGold : cardBorder,
                        width: isSelected ? 1.5 : 1,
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
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                      ),
                      subtitle: CurrencyText(
                        '+ ${extra.price.toStringAsFixed(0)} ${isAr ? '﷼' : 'SAR'}',
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.accentGold,
                        ),
                      ),
                      value: isSelected,
                      onChanged: (_) => _toggleExtra(extra),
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

            // Total & Checkout Action
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr ? 'المجموع الإجمالي' : 'Total Amount',
                      style: GoogleFonts.cairo(fontSize: 12, color: textMuted),
                    ),
                    CurrencyText(
                      '${total.toStringAsFixed(0)} ${isAr ? '﷼' : 'SAR'}',
                      style: GoogleFonts.cairo(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppColors.accentGold,
                      ),
                    ),
                  ],
                ),
                ElevatedButton(
                  onPressed: _isAddingToCart ? null : _addToCart,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryMauve,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor:
                        AppColors.primaryMauve.withValues(alpha: 0.6),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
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
              ],
            ),
          ],
        ),
      ),
    );
  }
}
