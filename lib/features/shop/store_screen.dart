import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/constants/app_colors.dart';
import '../../core/localization/locale_provider.dart';
import '../../core/widgets/saudi_riyal_symbol.dart';
import 'data/shop_repository.dart';

class StoreScreen extends ConsumerStatefulWidget {
  const StoreScreen({super.key});

  @override
  ConsumerState<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends ConsumerState<StoreScreen> {
  final _searchController = TextEditingController();
  String _selectedCategory = 'الكل';
  final List<String> _categoriesAr = [
    'الكل',
    'أغذية ومأكولات',
    'عطور وبخور',
    'مقتنيات وتحف',
    'حِرَف يدوية'
  ];
  final List<String> _categoriesEn = [
    'All',
    'Food & Sweets',
    'Perfumes & Incense',
    'Collectibles',
    'Handicrafts'
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsListProvider);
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
    final inputBg = isDark ? const Color(0xFF191222) : const Color(0xFFF7F4F9);

    final categories = isAr ? _categoriesAr : _categoriesEn;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            isAr ? Icons.arrow_back_ios_new_rounded : Icons.arrow_back_ios_new_rounded,
            color: textPrimary,
            size: 20,
          ),
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: Text(
          isAr ? 'بازار مُضيف التراثي' : 'Modeef Heritage Bazaar',
          style: GoogleFonts.cairo(
            color: textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color:
                    isDark ? const Color(0xFF231A2D) : const Color(0xFFF0EAF5),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.shopping_bag_outlined,
                  color: AppColors.accentGold, size: 20),
            ),
            onPressed: () => context.push('/cart'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // 1. Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Container(
              decoration: BoxDecoration(
                color: inputBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cardBorder, width: 1.2),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                cursorColor: AppColors.primaryMauve,
                style: GoogleFonts.cairo(
                  color: textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
                decoration: InputDecoration(
                  hintText: isAr
                      ? 'ابحث عن مقتنيات، تمور، عطور، تحف...'
                      : 'Search items, dates, perfume...',
                  hintStyle: GoogleFonts.cairo(
                    color: textMuted.withValues(alpha: 0.7),
                    fontSize: 13,
                  ),
                  prefixIcon: const Icon(Icons.search,
                      color: AppColors.primaryMauve, size: 22),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.clear, color: textMuted, size: 18),
                          onPressed: () =>
                              setState(() => _searchController.clear()),
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                ),
              ),
            ),
          ),

          // 2. Categories Horizontal Chips
          SizedBox(
            height: 42,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              itemCount: categories.length,
              separatorBuilder: (context, index) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final cat = categories[index];
                final isSelected = (_selectedCategory == cat) ||
                    (_selectedCategory == 'الكل' &&
                        cat == (isAr ? 'الكل' : 'All'));

                final pillBg = isSelected
                    ? AppColors.primaryMauve
                    : (isDark
                        ? const Color(0xFF1E1624)
                        : const Color(0xFFEBE6EE));
                final pillText = isSelected
                    ? Colors.white
                    : (isDark
                        ? const Color(0xFFA59BAE)
                        : const Color(0xFF6B6274));

                return GestureDetector(
                  onTap: () => setState(() => _selectedCategory = cat),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: pillBg,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      cat,
                      style: GoogleFonts.cairo(
                        color: pillText,
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.w500,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 12),

          // 3. Products Grid
          Expanded(
            child: productsAsync.when(
              data: (products) {
                final query = _searchController.text.toLowerCase();
                final filtered = products.where((prod) {
                  final matchesCat = _selectedCategory == 'الكل' ||
                      _selectedCategory == 'All' ||
                      prod.category.contains(_selectedCategory);
                  final matchesSearch = query.isEmpty ||
                      prod.title.toLowerCase().contains(query) ||
                      prod.description.toLowerCase().contains(query);
                  return matchesCat && matchesSearch;
                }).toList();

                if (filtered.isEmpty) {
                  final isSearchingOrFilter = _searchController.text.isNotEmpty || (_selectedCategory != 'الكل' && _selectedCategory != 'All');
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: AppColors.primaryMauve.withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.storefront_outlined, color: AppColors.primaryMauve, size: 48),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            isSearchingOrFilter
                                ? (isAr ? 'لا توجد منتجات مطابقة للبحث' : 'No products found')
                                : (isAr ? 'بازار مُضيف التراثي' : 'Mofeef Bazaar'),
                            style: GoogleFonts.cairo(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: textPrimary,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            isSearchingOrFilter
                                ? (isAr ? 'جرب البحث بكلمات أخرى أو اختر فئة مختلفة' : 'Try searching with different terms')
                                : (isAr ? 'سيتم إطلاق منتجات وتذكارات البازار قريباً، يمكنك استكشاف المسارات وتأجير السيارات' : 'Bazaar products coming soon. Check out our tours and car rentals.'),
                            style: GoogleFonts.cairo(fontSize: 13, color: textMuted, height: 1.5),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 22),
                          ElevatedButton(
                            onPressed: () {
                              if (isSearchingOrFilter) {
                                setState(() {
                                  _searchController.clear();
                                  _selectedCategory = isAr ? 'الكل' : 'All';
                                });
                              } else {
                                context.push('/trails');
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryMauve,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                isSearchingOrFilter
                                    ? (isAr ? 'إعادة ضبط البحث' : 'Reset Search')
                                    : (isAr ? 'استكشف التجارب والمسارات' : 'Explore Trails'),
                                style: GoogleFonts.cairo(
                                    fontWeight: FontWeight.bold,
                                    height: 1.25),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return GridView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 110),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.58,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final prod = filtered[index];
                    return GestureDetector(
                      onTap: () => context.push('/product/${prod.id}'),
                      child: Container(
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: cardBorder, width: 1.2),
                          boxShadow: isDark
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.25),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                              : [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.04),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Product Image
                            Stack(
                              children: [
                                CachedNetworkImage(
                                  imageUrl: prod.imageUrl,
                                  height: 118,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                  placeholder: (_, __) => Container(
                                    height: 118,
                                    color: isDark
                                        ? const Color(0xFF221A2A)
                                        : const Color(0xFFECE7EF),
                                  ),
                                  errorWidget: (_, __, ___) => Container(
                                    height: 118,
                                    color: isDark
                                        ? const Color(0xFF221A2A)
                                        : const Color(0xFFECE7EF),
                                    child: Icon(
                                        Icons.image_not_supported_outlined,
                                        color: textMuted),
                                  ),
                                ),
                                if (prod.discountPercent != null &&
                                    prod.discountPercent!.isNotEmpty)
                                  Positioned(
                                    top: 8,
                                    right: isAr ? 8 : null,
                                    left: isAr ? null : 8,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 7, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppColors.error,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        prod.discountPercent!,
                                        style: GoogleFonts.cairo(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),

                            // Details
                            Expanded(
                              child: Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(10, 6, 10, 8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          prod.category,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.cairo(
                                            color: AppColors.accentGold,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          prod.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.cairo(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                            color: textPrimary,
                                            height: 1.25,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Flexible(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              CurrencyText(
                                                prod.price,
                                                style: GoogleFonts.cairo(
                                                  color: AppColors.accentGold,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 13.5,
                                                ),
                                              ),
                                              if (prod.originalPrice !=
                                                  prod.price)
                                                CurrencyText(
                                                  prod.originalPrice,
                                                  style: GoogleFonts.cairo(
                                                    decoration: TextDecoration
                                                        .lineThrough,
                                                    color: textMuted,
                                                    fontSize: 10,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.all(7),
                                          decoration: BoxDecoration(
                                            color: isDark
                                                ? const Color(0xFF2B2034)
                                                : const Color(0xFFEDE7F2),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: const Icon(
                                            Icons.add_shopping_cart,
                                            size: 16,
                                            color: AppColors.primaryMauve,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(
                child: CircularProgressIndicator(color: AppColors.primaryMauve),
              ),
              error: (_, __) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      isAr
                          ? 'تعذر تحميل منتجات البازار'
                          : 'Failed to load products',
                      style: GoogleFonts.cairo(color: textMuted, fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => ref.refresh(productsListProvider),
                      child: Text(
                        isAr ? 'إعادة المحاولة' : 'Retry',
                        style: GoogleFonts.cairo(
                          color: AppColors.accentGold,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
