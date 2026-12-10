
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/utils/share_helper.dart';
import '../../../core/widgets/image_viewer_dialog.dart';
import '../../../core/widgets/saudi_riyal_symbol.dart';
import '../../auth/auth_provider.dart';
import '../../booking/data/booking_draft.dart';
import '../data/car_repository.dart';
import '../../wishlist/data/wishlist_repository.dart';

class CarDetailScreen extends ConsumerStatefulWidget {
  final dynamic carId;

  const CarDetailScreen({super.key, required this.carId});

  @override
  ConsumerState<CarDetailScreen> createState() => _CarDetailScreenState();
}

class _CarDetailScreenState extends ConsumerState<CarDetailScreen> {
  int _selectedImageIndex = 0;

  void _openBookingSheet(BuildContext context, CarModel car) {
    final isAuthenticated = ref.read(authProvider).isAuthenticated;
    if (!isAuthenticated) {
      context.push('/login');
      return;
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => _CarBookingBottomSheet(car: car),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentLocale = ref.watch(localeProvider);
    final isAuthenticated = ref.watch(authProvider).isAuthenticated;
    final isAr = currentLocale.languageCode == 'ar';
    final carAsync = ref.watch(carDetailProvider(widget.carId));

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
      body: carAsync.when(
        data: (car) {
          final images = car.gallery.isNotEmpty ? car.gallery : [car.imageUrl];
          final currentImage = _selectedImageIndex < images.length
              ? images[_selectedImageIndex]
              : car.imageUrl;

          return Stack(
            children: [
              CustomScrollView(
                slivers: [
                  SliverAppBar(
                    expandedHeight: 320,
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
                                      .isFavorite(widget.carId, 'car')
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                              color: ref
                                      .watch(wishlistProvider)
                                      .isFavorite(widget.carId, 'car')
                                  ? AppColors.error
                                  : AppColors.accentGold,
                            ),
                            onPressed: () async {
                              final added = await ref
                                  .read(wishlistProvider.notifier)
                                  .toggleFavorite(
                                    WishlistItemModel(
                                      id: int.tryParse(
                                              widget.carId.toString()) ??
                                          0,
                                      objectId: int.tryParse(
                                              widget.carId.toString()) ??
                                          0,
                                      objectModel: 'car',
                                      title: car.title,
                                      imageUrl: car.imageUrl,
                                      price: car.price,
                                      location: car.locationName,
                                    ),
                                  );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      added
                                          ? (isAr
                                              ? 'تمت إضافة السيارة إلى المفضلة ❤️'
                                              : 'Added car to favorites ❤️')
                                          : (isAr
                                              ? 'تمت إزالة السيارة من المفضلة'
                                              : 'Removed from favorites'),
                                      style: GoogleFonts.cairo(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    backgroundColor: added
                                        ? AppColors.accentGold
                                        : AppColors.primaryMauve,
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
                                color: Colors.white, size: 20),
                            onPressed: () => ShareHelper.shareItem(
                              context: context,
                              title: car.title,
                              category: isAr
                                  ? 'تأجير سيارات فارهة'
                                  : 'Luxury Car Rental',
                              id: widget.carId.toString(),
                              price: '${car.price} ر.س / يوم',
                              location: car.locationName,
                              type: 'car',
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4.0, vertical: 8.0),
                        child: CircleAvatar(
                          backgroundColor: Colors.black.withValues(alpha: 0.55),
                          child: IconButton(
                            icon: const Icon(Icons.fullscreen,
                                color: Colors.white, size: 20),
                            onPressed: () => ImageViewerDialog.show(
                              context,
                              images: images,
                              initialIndex: _selectedImageIndex,
                            ),
                          ),
                        ),
                      ),
                    ],
                    flexibleSpace: FlexibleSpaceBar(
                      background: GestureDetector(
                        onTap: () => ImageViewerDialog.show(
                          context,
                          images: images,
                          initialIndex: _selectedImageIndex,
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CachedNetworkImage(
                              imageUrl: currentImage,
                              fit: BoxFit.cover,
                              errorWidget: (context, url, error) => Container(
                                color: cardBg,
                                child: const Icon(Icons.directions_car,
                                    color: AppColors.accentGold, size: 80),
                              ),
                            ),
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
                            Positioned(
                              bottom: 12,
                              right: isAr ? 16 : null,
                              left: isAr ? null : 16,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.photo_library_outlined,
                                        size: 14, color: AppColors.accentGold),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${_selectedImageIndex + 1}/${images.length}',
                                      style: GoogleFonts.cairo(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Content Body
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Thumbnails row if multiple images
                          if (images.length > 1) ...[
                            SizedBox(
                              height: 60,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: images.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(width: 8),
                                itemBuilder: (context, idx) {
                                  final isSel = idx == _selectedImageIndex;
                                  return GestureDetector(
                                    onTap: () => setState(
                                        () => _selectedImageIndex = idx),
                                    child: Container(
                                      width: 80,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: isSel
                                              ? AppColors.accentGold
                                              : Colors.transparent,
                                          width: 2,
                                        ),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: CachedNetworkImage(
                                        imageUrl: images[idx],
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],

                          // Category & Rating
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 5),
                                decoration: BoxDecoration(
                                  color: AppColors.accentGold
                                      .withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppColors.accentGold
                                        .withValues(alpha: 0.3),
                                  ),
                                ),
                                child: Text(
                                  car.category,
                                  style: GoogleFonts.cairo(
                                    color: AppColors.accentGold,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  const Icon(Icons.star,
                                      color: AppColors.accentGold, size: 18),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${car.rating}',
                                    style: GoogleFonts.cairo(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: textPrimary,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    isAr
                                        ? '(${car.reviewsCount} تقييم)'
                                        : '(${car.reviewsCount} reviews)',
                                    style: GoogleFonts.cairo(
                                      fontSize: 12,
                                      color: textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          Text(
                            car.title,
                            style: GoogleFonts.cairo(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),

                          Row(
                            children: [
                              const Icon(Icons.location_on_outlined,
                                  size: 16, color: AppColors.accentGold),
                              const SizedBox(width: 4),
                              Text(
                                car.locationName ??
                                    (isAr
                                        ? 'المملكة العربية السعودية'
                                        : 'Saudi Arabia'),
                                style: GoogleFonts.cairo(
                                  fontSize: 13,
                                  color: textMuted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),

                          // Specs Grid
                          Text(
                            isAr ? 'المواصفات الأساسية' : 'Key Specifications',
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
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: cardBorder),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: _buildSpecBox(
                                        Icons.people_outline,
                                        isAr ? 'السعة' : 'Capacity',
                                        isAr
                                            ? '${car.passengerCount} ركاب'
                                            : '${car.passengerCount} Seats',
                                        textPrimary,
                                        textMuted,
                                      ),
                                    ),
                                    Container(
                                        width: 1,
                                        height: 45,
                                        color: cardBorder),
                                    Expanded(
                                      child: _buildSpecBox(
                                        Icons.meeting_room_outlined,
                                        isAr ? 'الأبواب' : 'Doors',
                                        isAr
                                            ? '${car.doors} أبواب'
                                            : '${car.doors} Doors',
                                        textPrimary,
                                        textMuted,
                                      ),
                                    ),
                                    Container(
                                        width: 1,
                                        height: 45,
                                        color: cardBorder),
                                    Expanded(
                                      child: _buildSpecBox(
                                        Icons.luggage_outlined,
                                        isAr ? 'الحقائب' : 'Baggage',
                                        isAr
                                            ? '${car.baggage} حقائب'
                                            : '${car.baggage} Bags',
                                        textPrimary,
                                        textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                                Divider(height: 24, color: cardBorder),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _buildSpecBox(
                                        Icons.settings_outlined,
                                        isAr ? 'ناقل الحركة' : 'Transmission',
                                        car.transmission,
                                        textPrimary,
                                        textMuted,
                                      ),
                                    ),
                                    Container(
                                        width: 1,
                                        height: 45,
                                        color: cardBorder),
                                    Expanded(
                                      child: _buildSpecBox(
                                        Icons.local_gas_station_outlined,
                                        isAr ? 'الوقود' : 'Fuel',
                                        isAr ? 'بنزين 95' : 'Petrol 95',
                                        textPrimary,
                                        textMuted,
                                      ),
                                    ),
                                    Container(
                                        width: 1,
                                        height: 45,
                                        color: cardBorder),
                                    Expanded(
                                      child: _buildSpecBox(
                                        Icons.ac_unit_outlined,
                                        isAr ? 'التكييف' : 'A/C',
                                        isAr ? 'مركزي حديث' : 'Climate Control',
                                        textPrimary,
                                        textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),

                          // Description
                          Text(
                            isAr ? 'نبذة عن السيارة' : 'About Vehicle',
                            style: GoogleFonts.cairo(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            car.description,
                            style: GoogleFonts.cairo(
                              fontSize: 14,
                              height: 1.7,
                              color: textMuted,
                            ),
                          ),
                          const SizedBox(height: 24),

                          // Features & Inclusions
                          Text(
                            isAr
                                ? 'المميزات والخدمات المشمولة'
                                : 'Features & Included Services',
                            style: GoogleFonts.cairo(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildFeatureRow(
                            Icons.verified_outlined,
                            isAr
                                ? 'تأمين شامل ضد الحوادث والمسؤولية'
                                : 'Comprehensive insurance included',
                            textPrimary,
                          ),
                          const SizedBox(height: 10),
                          _buildFeatureRow(
                            Icons.gps_fixed,
                            isAr
                                ? 'نظام ملاحة وخرائط ذكي ومحدث'
                                : 'Smart updated GPS navigation system',
                            textPrimary,
                          ),
                          const SizedBox(height: 10),
                          _buildFeatureRow(
                            Icons.clean_hands_outlined,
                            isAr
                                ? 'استلام وتسليم معقم بالكامل مع باقة ضيافة'
                                : 'Fully sanitized delivery with hospitality pack',
                            textPrimary,
                          ),
                          const SizedBox(height: 10),
                          _buildFeatureRow(
                            Icons.support_agent_outlined,
                            isAr
                                ? 'دعم ومساعدة على الطريق على مدار 24 ساعة'
                                : '24/7 roadside assistance support',
                            textPrimary,
                          ),
                          const SizedBox(height: 10),
                          _buildFeatureRow(
                            Icons.person_pin,
                            isAr
                                ? 'خيار إضافة سائق خاص محترف مرخص'
                                : 'Optional licensed private chauffeur service',
                            textPrimary,
                          ),

                          if (car.features.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: car.features.map((f) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: cardBg,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: cardBorder),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.check,
                                          size: 14,
                                          color: AppColors.accentGold),
                                      const SizedBox(width: 6),
                                      Text(
                                        f.title,
                                        style: GoogleFonts.cairo(
                                          fontSize: 12,
                                          color: textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                          const SizedBox(height: 32),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // Bottom Sticky Bar
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : Colors.white,
                    border: Border(top: BorderSide(color: cardBorder)),
                    boxShadow: [
                      BoxShadow(
                        color:
                            Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, -4),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    child: Row(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isAr ? 'سعر الإيجار اليومي' : 'Daily Rental Rate',
                              style: GoogleFonts.cairo(
                                fontSize: 11,
                                color: textMuted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            CurrencyText(
                              car.pricePerDay,
                              style: GoogleFonts.cairo(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppColors.accentGold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              if (!isAuthenticated) {
                                context.push('/login');
                                return;
                              }
                              _openBookingSheet(context, car);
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
                                        : (isAr ? 'احجز الآن' : 'Book Now'),
                                    style: GoogleFonts.cairo(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                      height: 1.25,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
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
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            title: Text(
              isAr ? 'تفاصيل السيارة' : 'Car Details',
              style: GoogleFonts.cairo(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: textPrimary),
            ),
          ),
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline,
                    size: 48, color: AppColors.error),
                const SizedBox(height: 12),
                Text(
                  isAr
                      ? 'تعذر تحميل تفاصيل السيارة'
                      : 'Failed to load car details',
                  style: GoogleFonts.cairo(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => ref.refresh(carDetailProvider(widget.carId)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryMauve,
                    foregroundColor: Colors.white,
                  ),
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

  Widget _buildSpecBox(IconData icon, String title, String value,
      Color textPrimary, Color textMuted) {
    return Column(
      children: [
        Icon(icon, color: AppColors.accentGold, size: 22),
        const SizedBox(height: 4),
        Text(
          title,
          style: GoogleFonts.cairo(fontSize: 11, color: textMuted),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: GoogleFonts.cairo(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildFeatureRow(IconData icon, String text, Color textPrimary) {
    return Row(
      children: [
        const Icon(Icons.check_circle_outline,
            color: AppColors.accentGold, size: 18),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.cairo(fontSize: 13, color: textPrimary),
          ),
        ),
      ],
    );
  }
}

class _CarBookingBottomSheet extends StatefulWidget {
  final CarModel car;

  const _CarBookingBottomSheet({required this.car});

  @override
  State<_CarBookingBottomSheet> createState() => _CarBookingBottomSheetState();
}

class _CarBookingBottomSheetState extends State<_CarBookingBottomSheet> {
  int _selectedTab = 0; // 0: احجز (Book), 1: استفسار (Inquire)
  late DateTime _startDate;
  late DateTime _endDate;
  int _carCount = 1;
  final Set<int> _selectedExtraIndices = {};
  late String _pickupLocation;
  final TextEditingController _inquiryController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _startDate = DateTime.now().add(const Duration(days: 4));
    _endDate = _startDate.add(const Duration(days: 6)); // 7 days inclusive
    _carCount = 1; // Default to 1
    _pickupLocation = widget.car.locationName ?? 'جدة';
  }

  @override
  void dispose() {
    _inquiryController.dispose();
    super.dispose();
  }

  /// Calculates inclusive rental days (e.g., from 8th to 12th is 5 full days: 8, 9, 10, 11, 12).
  int get _daysCount {
    final start = DateTime(_startDate.year, _startDate.month, _startDate.day);
    final end = DateTime(_endDate.year, _endDate.month, _endDate.day);
    final diff = end.difference(start).inDays;
    return diff < 0 ? 1 : (diff + 1);
  }

  double get _baseDailyRate {
    return widget.car.salePrice != null && widget.car.salePrice! > 0
        ? widget.car.salePrice!
        : widget.car.price;
  }

  double get _carBaseTotal =>
      _carCount > 0 ? (_baseDailyRate * _daysCount * _carCount) : 0.0;

  double get _extrasTotal {
    double sum = 0.0;
    for (final extra in widget.car.extraPrices) {
      if (_selectedExtraIndices.contains(extra.index)) {
        sum += extra.price;
      }
    }
    return sum;
  }

  double get _feesTotal {
    double sum = 0.0;
    for (final fee in widget.car.bookingFees) {
      sum += fee.price;
    }
    return sum;
  }

  double get _grandTotal => _carBaseTotal + _extrasTotal + _feesTotal;

  String _formatDate(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    final year = d.year.toString();
    return '$day/$month/$year';
  }

  String _formatPrice(double price, bool isAr) {
    final intVal = price.round();
    final str = intVal.toString();
    String formatted;
    if (intVal >= 1000) {
      final reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
      formatted = str.replaceAllMapped(reg, (Match m) => '${m[1]}.');
    } else {
      formatted = str;
    }
    return isAr ? '$formattedريال' : '$formatted SAR';
  }

  String _formatDaysCount(int count, bool isAr) {
    if (!isAr) return count == 1 ? '1 day' : '$count days';
    if (count == 1) return 'يوم واحد';
    if (count == 2) return 'يومان';
    if (count >= 3 && count <= 10) return '$count أيام';
    return '$count يوماً';
  }

  String _getAdvanceNoticeText(DateTime start, bool isAr) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final startDate = DateTime(start.year, start.month, start.day);
    final days = startDate.difference(today).inDays;
    if (!isAr) {
      if (days <= 0) return 'Booked today';
      if (days == 1) return 'Booked 1 day in advance';
      return 'Booked $days days in advance';
    }
    if (days <= 0) return 'الحجز اليوم';
    if (days == 1) return 'الحجز غداً';
    if (days == 2) return 'الحجز قبل يومين';
    if (days >= 3 && days <= 10) return 'الحجز قبل $days أيام';
    return 'الحجز قبل $days يوماً';
  }

  Future<void> _pickDateRange(bool isDark, Color textPrimary) async {
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 180)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme(
              brightness: isDark ? Brightness.dark : Brightness.light,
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
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
    }
  }

  bool _isRouteExtra(String name) {
    return name.contains('-') || name.contains('→') || name.contains('إلى');
  }

  void _toggleExtra(CarExtraPrice extra) {
    setState(() {
      if (_selectedExtraIndices.contains(extra.index)) {
        _selectedExtraIndices.remove(extra.index);
      } else {
        if (_isRouteExtra(extra.name)) {
          // Deselect any other transport route to avoid the server restriction
          for (final other in widget.car.extraPrices) {
            if (_isRouteExtra(other.name)) {
              _selectedExtraIndices.remove(other.index);
            }
          }
        }
        _selectedExtraIndices.add(extra.index);
      }
    });
  }

  void _showFeeInfoDialog(CarBookingFee fee, bool isAr) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.darkCard : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.info_outline_rounded,
                color: AppColors.accentGold, size: 22),
            const SizedBox(width: 8),
            Text(
              fee.displayName(isAr),
              style: GoogleFonts.cairo(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
            ),
          ],
        ),
        content: Text(
          fee.displayDesc(isAr),
          style: GoogleFonts.cairo(
            fontSize: 13,
            height: 1.6,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              isAr ? 'حسناً' : 'OK',
              style: GoogleFonts.cairo(
                  fontWeight: FontWeight.bold, color: AppColors.primaryMauve),
            ),
          ),
        ],
      ),
    );
  }

  void _sendInquiry(bool isAr) {
    final text = _inquiryController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr ? 'يرجى كتابة نص الاستفسار أولاً' : 'Please type your inquiry',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    Navigator.pop(context);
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
                    ? 'تم إرسال استفسارك بنجاح، سيتواصل معك فريق مُضيف قريباً'
                    : 'Inquiry sent successfully. Support will contact you soon',
                style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.success,
      ),
    );
  }

  void _proceedToCheckout() {
    if (_carCount == 0 && _selectedExtraIndices.isEmpty) {
      final isAr = Localizations.localeOf(context).languageCode == 'ar';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'يرجى تحديد عدد السيارات أو اختيار مسار / خدمة إضافية للمتابعة'
                : 'Please select vehicle count or an extra option to proceed',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    Navigator.pop(context);

    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final selectedExtras = widget.car.extraPrices
        .where((e) => _selectedExtraIndices.contains(e.index))
        .toList();

    final effectiveCarCount = _carCount > 0 ? _carCount : 1;
    final carBasePrice = _carCount > 0 ? (_baseDailyRate * _daysCount * _carCount) : 0.0;

    final draft = BookingDraft(
      title: widget.car.title,
      serviceId: int.tryParse(widget.car.id) ?? 1,
      serviceType: 'car',
      imageUrl: widget.car.imageUrl,
      location: widget.car.locationName ?? _pickupLocation,
      date: _startDate,
      endDate: _endDate,
      unitPrice: _carCount > 0 ? _baseDailyRate : 0.0,
      personItems: _carCount > 0
          ? [
              BookingPersonItem(
                name: isAr
                    ? '${widget.car.title} (${_formatDaysCount(_daysCount, true)} × $_carCount سيارة)'
                    : '${widget.car.title} ($_daysCount days × $_carCount cars)',
                price: carBasePrice,
                quantity: _carCount,
              ),
            ]
          : [],
      extraItems: [
        ...selectedExtras.map((extra) => BookingExtraItem(
              index: extra.index,
              name: extra.name,
              price: extra.price,
            )),
        ...widget.car.bookingFees.map((fee) => BookingExtraItem(
              index: 990 + widget.car.bookingFees.indexOf(fee),
              name: fee.displayName(isAr),
              price: fee.price,
            )),
      ],
      totalAmount: _grandTotal,
    );

    context.push('/checkout/${widget.car.id}', extra: draft);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgContainer = isDark ? AppColors.darkCard : Colors.white;
    final stepperBg =
        isDark ? AppColors.darkCardAlt : AppColors.lightBackgroundSecondary;
    final dividerColor =
        isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final brandPrimary = AppColors.primaryMauve;
    final brandAccent = AppColors.accentGold;
    final textWhite =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSlate =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final isAr = Localizations.localeOf(context).languageCode == 'ar';

    final advanceNoticeText = _getAdvanceNoticeText(_startDate, isAr);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      decoration: BoxDecoration(
        color: bgContainer,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 14,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag Handle
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: dividerColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 1. Top Tabs (احجز | استفسار)
          Column(
            children: [
              Row(
                children: [
                  // Tab 0: احجز (Book)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedTab = 0),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: _selectedTab == 0
                                  ? brandPrimary
                                  : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.calendar_month_outlined,
                              size: 18,
                              color: _selectedTab == 0
                                  ? brandPrimary
                                  : textSlate,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              isAr ? 'احجز' : 'Book',
                              style: GoogleFonts.cairo(
                                fontSize: 15,
                                fontWeight: _selectedTab == 0
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                color: _selectedTab == 0
                                    ? brandPrimary
                                    : textSlate,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Tab 1: استفسار (Inquire)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedTab = 1),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: _selectedTab == 1
                                  ? brandPrimary
                                  : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.mail_outline_rounded,
                              size: 18,
                              color: _selectedTab == 1
                                  ? brandPrimary
                                  : textSlate,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              isAr ? 'استفسار' : 'Inquire',
                              style: GoogleFonts.cairo(
                                fontSize: 15,
                                fontWeight: _selectedTab == 1
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                color: _selectedTab == 1
                                    ? brandPrimary
                                    : textSlate,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Divider(color: dividerColor, height: 1, thickness: 1),
            ],
          ),
          const SizedBox(height: 16),

          // View Content based on Tab
          Flexible(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: _selectedTab == 1
                  ? _buildInquiryView(isAr, isDark, stepperBg, dividerColor,
                      textWhite, textSlate, brandPrimary)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 2. تاريخ الاستلام (Pickup and Rental Date Range)
                        GestureDetector(
                          onTap: () => _pickDateRange(isDark, textWhite),
                          behavior: HitTestBehavior.opaque,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.calendar_month_outlined,
                                    size: 18,
                                    color: brandAccent,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    isAr ? 'تاريخ الاستلام' : 'Pickup Date',
                                    style: GoogleFonts.cairo(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: textSlate,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _formatDate(_startDate),
                                    style: GoogleFonts.cairo(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: textWhite,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                    child: Icon(
                                      isAr
                                          ? Icons.arrow_back_rounded
                                          : Icons.arrow_forward_rounded,
                                      size: 20,
                                      color: brandAccent,
                                    ),
                                  ),
                                  Text(
                                    _formatDate(_endDate),
                                    style: GoogleFonts.cairo(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: textWhite,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                advanceNoticeText,
                                style: GoogleFonts.cairo(
                                  fontSize: 12,
                                  color: textSlate,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),
                        Divider(color: dividerColor, height: 1, thickness: 1),
                        const SizedBox(height: 14),

                        // 3. العدد (Quantity / Stepper)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.tag_rounded,
                                    color: brandAccent, size: 18),
                                const SizedBox(width: 8),
                                Text(
                                  isAr ? 'العدد' : 'Quantity',
                                  style: GoogleFonts.cairo(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: textSlate,
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              height: 38,
                              decoration: BoxDecoration(
                                color: stepperBg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: dividerColor),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.remove, size: 18),
                                    color: _carCount > 1
                                        ? textWhite
                                        : textSlate.withValues(alpha: 0.4),
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                    constraints: const BoxConstraints(),
                                    onPressed: _carCount > 1
                                        ? () => setState(() => _carCount--)
                                        : null,
                                  ),
                                  Container(
                                    constraints:
                                        const BoxConstraints(minWidth: 32),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '$_carCount',
                                      style: GoogleFonts.cairo(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: textWhite,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.add, size: 18),
                                    color: textWhite,
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                    constraints: const BoxConstraints(),
                                    onPressed: () =>
                                        setState(() => _carCount++),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        // 4. أسعار إضافية (Extra Options)
                        if (widget.car.extraPrices.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Divider(color: dividerColor, height: 1, thickness: 1),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Icon(Icons.add_circle_outline_rounded,
                                  color: brandAccent, size: 18),
                              const SizedBox(width: 8),
                              Text(
                                isAr ? 'أسعار إضافية' : 'Extra Options',
                                style: GoogleFonts.cairo(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: textSlate,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ...widget.car.extraPrices.map((extra) {
                            final isSelected =
                                _selectedExtraIndices.contains(extra.index);
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: InkWell(
                                onTap: () => _toggleExtra(extra),
                                borderRadius: BorderRadius.circular(8),
                                child: Row(
                                  children: [
                                    // Checkbox at Right edge (in RTL)
                                    Container(
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? brandPrimary
                                            : Colors.transparent,
                                        borderRadius:
                                            BorderRadius.circular(4),
                                        border: Border.all(
                                          color: isSelected
                                              ? brandPrimary
                                              : (isDark
                                                  ? Colors.white.withValues(alpha: 0.6)
                                                  : dividerColor),
                                          width: 1.5,
                                        ),
                                      ),
                                      child: isSelected
                                          ? const Icon(Icons.check,
                                              size: 14, color: Colors.white)
                                          : null,
                                    ),
                                    const SizedBox(width: 10),
                                    // Name in middle
                                    Expanded(
                                      child: Text(
                                        extra.name,
                                        style: GoogleFonts.cairo(
                                          fontSize: 14,
                                          fontWeight: isSelected
                                              ? FontWeight.bold
                                              : FontWeight.w600,
                                          color: textWhite,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    // Price at Left edge (in RTL)
                                    CurrencyText(
                                      _formatPrice(extra.price, isAr),
                                      style: GoogleFonts.cairo(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: brandAccent,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ],

                        // 5. Booking Fees (رسوم المعدات / رسوم المرفق)
                        if (widget.car.bookingFees.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          ...widget.car.bookingFees.map((fee) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  Text(
                                    fee.displayName(isAr),
                                    style: GoogleFonts.cairo(
                                      fontSize: 14,
                                      color: textSlate,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  GestureDetector(
                                    onTap: () => _showFeeInfoDialog(fee, isAr),
                                    child: Icon(
                                      Icons.info_outline_rounded,
                                      size: 16,
                                      color: textSlate,
                                    ),
                                  ),
                                  const Spacer(),
                                  CurrencyText(
                                    _formatPrice(fee.price, isAr),
                                    style: GoogleFonts.cairo(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: textWhite,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],

                        // 6. Summary Breakdown
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: stepperBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: dividerColor),
                          ),
                          child: Column(
                            children: [
                              if (_carCount > 0) ...[
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      isAr
                                          ? 'إيجار السيارة (${_formatDaysCount(_daysCount, true)} × $_carCount):'
                                          : 'Car Rental ($_daysCount days × $_carCount):',
                                      style: GoogleFonts.cairo(
                                          fontSize: 12, color: textSlate),
                                    ),
                                    CurrencyText(
                                      _formatPrice(_carBaseTotal, isAr),
                                      style: GoogleFonts.cairo(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: textWhite,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              if (_extrasTotal > 0) ...[
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      isAr
                                          ? 'الخيارات الإضافية:'
                                          : 'Extra Options:',
                                      style: GoogleFonts.cairo(
                                          fontSize: 12, color: textSlate),
                                    ),
                                    CurrencyText(
                                      '+${_formatPrice(_extrasTotal, isAr)}',
                                      style: GoogleFonts.cairo(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: brandAccent,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              if (_feesTotal > 0) ...[
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      isAr ? 'رسوم الحجز:' : 'Booking Fees:',
                                      style: GoogleFonts.cairo(
                                          fontSize: 12, color: textSlate),
                                    ),
                                    CurrencyText(
                                      '+${_formatPrice(_feesTotal, isAr)}',
                                      style: GoogleFonts.cairo(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: textWhite,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              Divider(height: 16, color: dividerColor),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    isAr ? 'الإجمالي المستحق:' : 'Total Due:',
                                    style: GoogleFonts.cairo(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: textWhite,
                                    ),
                                  ),
                                  CurrencyText(
                                    _formatPrice(_grandTotal, isAr),
                                    style: GoogleFonts.cairo(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: brandAccent,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
            ),
          ),

          // Bottom Proceed Button
          if (_selectedTab == 0) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _proceedToCheckout,
                style: ElevatedButton.styleFrom(
                  backgroundColor: brandPrimary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.check_circle_outline_rounded, size: 18),
                    const SizedBox(width: 8),
                    Flexible(
                      child: CurrencyText(
                        isAr
                            ? 'احجز الآن • ${_formatPrice(_grandTotal, isAr)}'
                            : 'Book Now • ${_formatPrice(_grandTotal, isAr)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.cairo(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInquiryView(bool isAr, bool isDark, Color cardBg,
      Color cardBorder, Color textPrimary, Color textMuted, Color brandPrimary) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isAr
              ? 'هل لديك أي استفسار حول هذه السيارة؟'
              : 'Have a question about this vehicle?',
          style: GoogleFonts.cairo(
              fontSize: 15, fontWeight: FontWeight.bold, color: textPrimary),
        ),
        const SizedBox(height: 6),
        Text(
          isAr
              ? 'يمكنك التواصل المباشر مع فريق الدعم الفني أو إرسال استفسارك وسيتم الرد عليك في أقرب وقت.'
              : 'You can contact customer support or send an inquiry and our team will get back to you shortly.',
          style: GoogleFonts.cairo(fontSize: 12, color: textMuted, height: 1.5),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _inquiryController,
          maxLines: 4,
          style: GoogleFonts.cairo(color: textPrimary, fontSize: 13),
          decoration: InputDecoration(
            hintText:
                isAr ? 'اكتب استفسارك هنا...' : 'Type your inquiry here...',
            hintStyle: GoogleFonts.cairo(color: textMuted, fontSize: 12),
            filled: true,
            fillColor: cardBg,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: cardBorder)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: cardBorder)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: brandPrimary, width: 1.5)),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton.icon(
            onPressed: () => _sendInquiry(isAr),
            icon: const Icon(Icons.send_rounded, size: 18),
            label: Text(
              isAr ? 'إرسال الاستفسار' : 'Send Inquiry',
              style:
                  GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: brandPrimary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
      ],
    );
  }
}
