import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/network/api_endpoints.dart';
import '../../auth/auth_provider.dart';

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  Future<void> _openWebAdmin(BuildContext context, bool isAr) async {
    final url = Uri.parse('${ApiEndpoints.baseUrlB}/admin');
    try {
      final launched = await launchUrl(url, mode: LaunchMode.externalApplication);
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr ? 'تعذر فتح لوحة التحكم على المتصفح' : 'Could not launch admin web portal',
              style: GoogleFonts.cairo(),
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAr ? 'حدث خطأ أثناء فتح الرابط' : 'Error opening admin portal',
              style: GoogleFonts.cairo(),
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentLocale = ref.watch(localeProvider);
    final isAr = currentLocale.languageCode == 'ar';
    final authState = ref.watch(authProvider);
    final user = authState.user;

    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final cardBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSub = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final displayName = (user?.displayName != null && user!.displayName.isNotEmpty)
        ? user.displayName
        : (isAr ? 'مشرف مُضيف' : 'Modeef Admin');
    final email = (user?.email != null && user!.email.isNotEmpty)
        ? user.email
        : 'admin@modeef-e.com';

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: textPrimary, size: 20),
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              context.go('/profile');
            }
          },
        ),
        title: Text(
          isAr ? 'لوحة التحكم والإدارة' : 'Admin & Control Panel',
          style: GoogleFonts.cairo(
            color: textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Admin Header Profile Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: cardBorder, width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: AppColors.primaryMauve.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.primaryMauve.withValues(alpha: 0.3),
                      ),
                    ),
                    child: const Icon(
                      Icons.admin_panel_settings_rounded,
                      color: AppColors.primaryMauve,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                displayName,
                                style: GoogleFonts.cairo(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.accentGold,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                isAr ? 'مشرف' : 'Admin',
                                style: GoogleFonts.cairo(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          email,
                          style: GoogleFonts.cairo(
                            fontSize: 12.5,
                            color: textSub,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 2. Overview Stats (إحصائيات المنصة)
            Text(
              isAr ? 'نظرة عامة على المنصة' : 'Platform Overview',
              style: GoogleFonts.cairo(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    title: isAr ? 'الحجوزات النشطة' : 'Active Bookings',
                    value: '128',
                    icon: Icons.confirmation_number_outlined,
                    color: AppColors.primaryMauve,
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    textPrimary: textPrimary,
                    textSub: textSub,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildStatCard(
                    title: isAr ? 'التجارب والمسارات' : 'Active Trails',
                    value: '24',
                    icon: Icons.explore_outlined,
                    color: const Color(0xFFD97706),
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    textPrimary: textPrimary,
                    textSub: textSub,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    title: isAr ? 'المتاحف والمعالم' : 'Museums',
                    value: '18',
                    icon: Icons.account_balance_outlined,
                    color: const Color(0xFF2563EB),
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    textPrimary: textPrimary,
                    textSub: textSub,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildStatCard(
                    title: isAr ? 'الفعاليات المتاحة' : 'Events',
                    value: '12',
                    icon: Icons.event_available_outlined,
                    color: const Color(0xFFE11D48),
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    textPrimary: textPrimary,
                    textSub: textSub,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // 3. Quick Management Actions (إدارة الخدمات)
            Text(
              isAr ? 'إدارة أقسام التطبيق' : 'Manage App Sections',
              style: GoogleFonts.cairo(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: cardBorder, width: 1.2),
              ),
              child: Column(
                children: [
                  _buildActionTile(
                    icon: Icons.calendar_month_rounded,
                    iconColor: AppColors.primaryMauve,
                    title: isAr ? 'متابعة الحجوزات والتذاكر' : 'Manage Reservations & Tickets',
                    subtitle: isAr ? 'استعراض سجل الحجوزات والتحقق منها' : 'View booking history and verification',
                    onTap: () => context.push('/reservations'),
                    isAr: isAr,
                    cardBorder: cardBorder,
                    textPrimary: textPrimary,
                    textSub: textSub,
                    showDivider: true,
                  ),
                  _buildActionTile(
                    icon: Icons.explore_rounded,
                    iconColor: const Color(0xFFD97706),
                    title: isAr ? 'المسارات والتجارب السياحية' : 'Tourist Trails & Experiences',
                    subtitle: isAr ? 'استعراض المسارات المعتمدة' : 'Browse registered trails and packages',
                    onTap: () => context.push('/trails'),
                    isAr: isAr,
                    cardBorder: cardBorder,
                    textPrimary: textPrimary,
                    textSub: textSub,
                    showDivider: true,
                  ),
                  _buildActionTile(
                    icon: Icons.account_balance_rounded,
                    iconColor: const Color(0xFF2563EB),
                    title: isAr ? 'المتاحف والمعالم الثقافية' : 'Museums & Cultural Sites',
                    subtitle: isAr ? 'استعراض قائمة المتاحف' : 'Browse museums and site details',
                    onTap: () => context.push('/museums'),
                    isAr: isAr,
                    cardBorder: cardBorder,
                    textPrimary: textPrimary,
                    textSub: textSub,
                    showDivider: true,
                  ),
                  _buildActionTile(
                    icon: Icons.confirmation_number_rounded,
                    iconColor: const Color(0xFFE11D48),
                    title: isAr ? 'الفعاليات والمواسم' : 'Events & Seasons',
                    subtitle: isAr ? 'استعراض الفعاليات القادمة' : 'Browse upcoming cultural events',
                    onTap: () => context.push('/events'),
                    isAr: isAr,
                    cardBorder: cardBorder,
                    textPrimary: textPrimary,
                    textSub: textSub,
                    showDivider: true,
                  ),
                  _buildActionTile(
                    icon: Icons.storefront_rounded,
                    iconColor: const Color(0xFF059669),
                    title: isAr ? 'بازار مُضيف التراثي' : 'Modeef Heritage Bazaar',
                    subtitle: isAr ? 'إدارة المقتنيات والمنتجات التراثية' : 'Manage shop products and goods',
                    onTap: () => context.push('/store'),
                    isAr: isAr,
                    cardBorder: cardBorder,
                    textPrimary: textPrimary,
                    textSub: textSub,
                    showDivider: true,
                  ),
                  _buildActionTile(
                    icon: Icons.account_balance_wallet_rounded,
                    iconColor: AppColors.accentGold,
                    title: isAr ? 'المحفظة والتقارير المالية' : 'Wallet & Financial Reports',
                    subtitle: isAr ? 'الرصيد والمعاملات المالية' : 'Balance and transaction history',
                    onTap: () => context.push('/wallet'),
                    isAr: isAr,
                    cardBorder: cardBorder,
                    textPrimary: textPrimary,
                    textSub: textSub,
                    showDivider: false,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // 4. Web Portal Card (Open Booking Core Web Dashboard)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.primaryMauve.withValues(alpha: isDark ? 0.25 : 0.12),
                    AppColors.accentGold.withValues(alpha: isDark ? 0.15 : 0.08),
                  ],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.accentGold.withValues(alpha: 0.35),
                  width: 1.2,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.accentGold.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.language_rounded,
                          color: AppColors.accentGold,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAr ? 'لوحة التحكم المركزية (الويب)' : 'Central Web Admin Portal',
                              style: GoogleFonts.cairo(
                                fontSize: 14.5,
                                fontWeight: FontWeight.bold,
                                color: textPrimary,
                              ),
                            ),
                            Text(
                              isAr
                                  ? 'للتحكم الكامل بالخدمات والأسعار والمستخدمين والمبيعات'
                                  : 'Full management of users, pricing, services & analytics',
                              style: GoogleFonts.cairo(
                                fontSize: 11.5,
                                color: textSub,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: () => _openWebAdmin(context, isAr),
                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      label: Text(
                        isAr ? 'فتح لوحة التحكم في المتصفح' : 'Open Web Dashboard',
                        style: GoogleFonts.cairo(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryMauve,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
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

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required Color cardBg,
    required Color cardBorder,
    required Color textPrimary,
    required Color textSub,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cardBorder, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                value,
                style: GoogleFonts.cairo(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: textPrimary,
                  height: 1.1,
                ),
              ),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: GoogleFonts.cairo(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: textSub,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required bool isAr,
    required Color cardBorder,
    required Color textPrimary,
    required Color textSub,
    required bool showDivider,
  }) {
    return Column(
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          title: Text(
            title,
            style: GoogleFonts.cairo(
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              color: textPrimary,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: GoogleFonts.cairo(
              fontSize: 11.5,
              color: textSub,
            ),
          ),
          trailing: Icon(
            isAr ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
            color: textSub,
            size: 20,
          ),
          onTap: onTap,
        ),
        if (showDivider)
          Divider(color: cardBorder, height: 1, indent: 16, endIndent: 16),
      ],
    );
  }
}
