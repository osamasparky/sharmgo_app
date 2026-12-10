import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:modeef/core/constants/app_colors.dart';

class CountryCodeModel {
  final String nameAr;
  final String nameEn;
  final String dialCode;
  final String flag;
  final String hint;

  const CountryCodeModel({
    required this.nameAr,
    required this.nameEn,
    required this.dialCode,
    required this.flag,
    this.hint = '5X XXX XXXX',
  });
}

const CountryCodeModel kDefaultCountry = CountryCodeModel(
  nameAr: 'المملكة العربية السعودية',
  nameEn: 'Saudi Arabia',
  dialCode: '+966',
  flag: '🇸🇦',
  hint: '5X XXX XXXX',
);

const List<CountryCodeModel> kCountryCodes = [
  CountryCodeModel(
    nameAr: 'المملكة العربية السعودية',
    nameEn: 'Saudi Arabia',
    dialCode: '+966',
    flag: '🇸🇦',
    hint: '5X XXX XXXX',
  ),
  CountryCodeModel(
    nameAr: 'مصر',
    nameEn: 'Egypt',
    dialCode: '+20',
    flag: '🇪🇬',
    hint: '1X XXXX XXXX',
  ),
  CountryCodeModel(
    nameAr: 'الإمارات العربية المتحدة',
    nameEn: 'United Arab Emirates',
    dialCode: '+971',
    flag: '🇦🇪',
    hint: '5X XXX XXXX',
  ),
  CountryCodeModel(
    nameAr: 'الكويت',
    nameEn: 'Kuwait',
    dialCode: '+965',
    flag: '🇰🇼',
    hint: 'X XXX XXXX',
  ),
  CountryCodeModel(
    nameAr: 'قطر',
    nameEn: 'Qatar',
    dialCode: '+974',
    flag: '🇶🇦',
    hint: 'X XXX XXXX',
  ),
  CountryCodeModel(
    nameAr: 'البحرين',
    nameEn: 'Bahrain',
    dialCode: '+973',
    flag: '🇧🇭',
    hint: 'X XXX XXXX',
  ),
  CountryCodeModel(
    nameAr: 'عُمان',
    nameEn: 'Oman',
    dialCode: '+968',
    flag: '🇴🇲',
    hint: 'X XXX XXXX',
  ),
  CountryCodeModel(
    nameAr: 'الأردن',
    nameEn: 'Jordan',
    dialCode: '+962',
    flag: '🇯🇴',
    hint: '7X XXX XXXX',
  ),
  CountryCodeModel(
    nameAr: 'العراق',
    nameEn: 'Iraq',
    dialCode: '+964',
    flag: '🇮🇶',
    hint: '7X XXXX XXXX',
  ),
  CountryCodeModel(
    nameAr: 'اليمن',
    nameEn: 'Yemen',
    dialCode: '+967',
    flag: '🇾🇪',
    hint: '7X XXX XXXX',
  ),
  CountryCodeModel(
    nameAr: 'لبنان',
    nameEn: 'Lebanon',
    dialCode: '+961',
    flag: '🇱🇧',
    hint: 'XX XXX XXX',
  ),
  CountryCodeModel(
    nameAr: 'سوريا',
    nameEn: 'Syria',
    dialCode: '+963',
    flag: '🇸🇾',
    hint: '9X XXX XXXX',
  ),
  CountryCodeModel(
    nameAr: 'فلسطين',
    nameEn: 'Palestine',
    dialCode: '+970',
    flag: '🇵🇸',
    hint: '5X XXX XXXX',
  ),
  CountryCodeModel(
    nameAr: 'المغرب',
    nameEn: 'Morocco',
    dialCode: '+212',
    flag: '🇲🇦',
    hint: '6X XXX XXXX',
  ),
  CountryCodeModel(
    nameAr: 'الجزائر',
    nameEn: 'Algeria',
    dialCode: '+213',
    flag: '🇩🇿',
    hint: '5X XXX XXXX',
  ),
  CountryCodeModel(
    nameAr: 'تونس',
    nameEn: 'Tunisia',
    dialCode: '+216',
    flag: '🇹🇳',
    hint: 'XX XXX XXX',
  ),
  CountryCodeModel(
    nameAr: 'السودان',
    nameEn: 'Sudan',
    dialCode: '+249',
    flag: '🇸🇩',
    hint: '9X XXX XXXX',
  ),
  CountryCodeModel(
    nameAr: 'ليبيا',
    nameEn: 'Libya',
    dialCode: '+218',
    flag: '🇱🇾',
    hint: '9X XXX XXXX',
  ),
  CountryCodeModel(
    nameAr: 'تركيا',
    nameEn: 'Turkey',
    dialCode: '+90',
    flag: '🇹🇷',
    hint: '5XX XXX XXXX',
  ),
  CountryCodeModel(
    nameAr: 'المملكة المتحدة',
    nameEn: 'United Kingdom',
    dialCode: '+44',
    flag: '🇬🇧',
    hint: '7XXX XXXXXX',
  ),
  CountryCodeModel(
    nameAr: 'الولايات المتحدة',
    nameEn: 'United States',
    dialCode: '+1',
    flag: '🇺🇸',
    hint: 'XXX XXX XXXX',
  ),
  CountryCodeModel(
    nameAr: 'كندا',
    nameEn: 'Canada',
    dialCode: '+1',
    flag: '🇨🇦',
    hint: 'XXX XXX XXXX',
  ),
  CountryCodeModel(
    nameAr: 'فرنسا',
    nameEn: 'France',
    dialCode: '+33',
    flag: '🇫🇷',
    hint: '6XX XX XX XX',
  ),
  CountryCodeModel(
    nameAr: 'ألمانيا',
    nameEn: 'Germany',
    dialCode: '+49',
    flag: '🇩🇪',
    hint: '1XX XXXXXXX',
  ),
  CountryCodeModel(
    nameAr: 'إيطاليا',
    nameEn: 'Italy',
    dialCode: '+39',
    flag: '🇮🇹',
    hint: '3XX XXXXXXX',
  ),
  CountryCodeModel(
    nameAr: 'إسبانيا',
    nameEn: 'Spain',
    dialCode: '+34',
    flag: '🇪🇸',
    hint: '6XX XX XX XX',
  ),
  CountryCodeModel(
    nameAr: 'الهند',
    nameEn: 'India',
    dialCode: '+91',
    flag: '🇮🇳',
    hint: '9XXXX XXXXX',
  ),
  CountryCodeModel(
    nameAr: 'باكستان',
    nameEn: 'Pakistan',
    dialCode: '+92',
    flag: '🇵🇰',
    hint: '3XX XXXXXXX',
  ),
  CountryCodeModel(
    nameAr: 'ماليزيا',
    nameEn: 'Malaysia',
    dialCode: '+60',
    flag: '🇲🇾',
    hint: '1X XXX XXXX',
  ),
  CountryCodeModel(
    nameAr: 'إندونيسيا',
    nameEn: 'Indonesia',
    dialCode: '+62',
    flag: '🇮🇩',
    hint: '8XX XXXX XXXX',
  ),
];

Future<CountryCodeModel?> showCountryCodePickerSheet({
  required BuildContext context,
  required bool isAr,
  required CountryCodeModel selected,
}) {
  return showModalBottomSheet<CountryCodeModel>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _CountryCodePickerModal(
      isAr: isAr,
      selected: selected,
    ),
  );
}

class _CountryCodePickerModal extends StatefulWidget {
  final bool isAr;
  final CountryCodeModel selected;

  const _CountryCodePickerModal({
    required this.isAr,
    required this.selected,
  });

  @override
  State<_CountryCodePickerModal> createState() =>
      _CountryCodePickerModalState();
}

class _CountryCodePickerModalState extends State<_CountryCodePickerModal> {
  late List<CountryCodeModel> _filteredList;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _filteredList = kCountryCodes;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearch(String query) {
    final clean = query.trim().toLowerCase();
    setState(() {
      if (clean.isEmpty) {
        _filteredList = kCountryCodes;
      } else {
        _filteredList = kCountryCodes.where((c) {
          final nameAr = c.nameAr.toLowerCase();
          final nameEn = c.nameEn.toLowerCase();
          final dial = c.dialCode.replaceAll('+', '').toLowerCase();
          return nameAr.contains(clean) ||
              nameEn.contains(clean) ||
              c.dialCode.contains(clean) ||
              dial.contains(clean);
        }).toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF191222) : Colors.white;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textMuted =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final cardBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final inputBg = isDark ? const Color(0xFF14191F) : const Color(0xFFF7F4F9);

    return Container(
      height: MediaQuery.of(context).size.height * 0.72,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Drag handle
          const SizedBox(height: 12),
          Container(
            width: 44,
            height: 4.5,
            decoration: BoxDecoration(
              color: textMuted.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(height: 14),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Text(
                  widget.isAr
                      ? 'اختر الدولة / رمز الاتصال'
                      : 'Select Country / Dial Code',
                  style: GoogleFonts.cairo(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: inputBg,
                      shape: BoxShape.circle,
                      border: Border.all(color: cardBorder),
                    ),
                    child: Icon(Icons.close, size: 18, color: textMuted),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Search Box
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              decoration: BoxDecoration(
                color: inputBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: cardBorder),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: _onSearch,
                style: GoogleFonts.cairo(color: textPrimary, fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: widget.isAr
                      ? 'ابحث باسم الدولة أو رمز الاتصال...'
                      : 'Search country name or code...',
                  hintStyle:
                      GoogleFonts.cairo(color: textMuted, fontSize: 12.5),
                  prefixIcon:
                      Icon(Icons.search_rounded, size: 20, color: textMuted),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.clear, size: 18, color: textMuted),
                          onPressed: () {
                            _searchController.clear();
                            _onSearch('');
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Divider
          Divider(color: cardBorder, height: 1),

          // List
          Expanded(
            child: _filteredList.isEmpty
                ? Center(
                    child: Text(
                      widget.isAr
                          ? 'لم يتم العثور على نتائج'
                          : 'No countries found',
                      style: GoogleFonts.cairo(color: textMuted, fontSize: 13),
                    ),
                  )
                : ListView.separated(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    separatorBuilder: (_, __) => Divider(
                        color: cardBorder.withValues(alpha: 0.5), height: 1),
                    itemCount: _filteredList.length,
                    itemBuilder: (ctx, index) {
                      final item = _filteredList[index];
                      final isSelected =
                          item.dialCode == widget.selected.dialCode &&
                              item.nameEn == widget.selected.nameEn;
                      return ListTile(
                        onTap: () => Navigator.pop(context, item),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 2),
                        leading: Container(
                          width: 36,
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: inputBg,
                            shape: BoxShape.circle,
                            border: Border.all(color: cardBorder),
                          ),
                          child: Text(
                            item.flag,
                            style: const TextStyle(fontSize: 18),
                          ),
                        ),
                        title: Text(
                          widget.isAr ? item.nameAr : item.nameEn,
                          style: GoogleFonts.cairo(
                            fontSize: 13.5,
                            fontWeight:
                                isSelected ? FontWeight.bold : FontWeight.w500,
                            color: isSelected
                                ? const Color(0xFF00ADB5)
                                : textPrimary,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              item.dialCode,
                              textDirection: TextDirection.ltr,
                              style: GoogleFonts.cairo(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                                color: isSelected
                                    ? const Color(0xFF00ADB5)
                                    : textMuted,
                              ),
                            ),
                            if (isSelected) ...[
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.check_circle_rounded,
                                size: 18,
                                color: Color(0xFF00ADB5),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

CountryCodeModel findCountryByPhone(String rawPhone) {
  var digits = rawPhone.replaceAll(RegExp(r'\D'), '');
  for (final c in kCountryCodes) {
    final dialDigits = c.dialCode.replaceAll('+', '');
    if (digits.startsWith(dialDigits)) {
      return c;
    }
  }
  return kDefaultCountry;
}

String normalizePhoneNumber(String rawPhone, CountryCodeModel country) {
  var digits = rawPhone.replaceAll(RegExp(r'\D'), '');
  final dialDigits = country.dialCode.replaceAll('+', '');
  if (digits.startsWith(dialDigits)) {
    digits = digits.substring(dialDigits.length);
  }
  if (digits.startsWith('0')) digits = digits.substring(1);
  return '${country.dialCode}$digits';
}

bool isValidPhoneNumber(String rawPhone, CountryCodeModel country) {
  var digits = rawPhone.replaceAll(RegExp(r'\D'), '');
  final dialDigits = country.dialCode.replaceAll('+', '');
  if (digits.startsWith(dialDigits)) {
    digits = digits.substring(dialDigits.length);
  }
  if (digits.startsWith('0')) digits = digits.substring(1);

  if (country.dialCode == '+966') {
    return digits.length == 9 && digits.startsWith('5');
  }
  return digits.length >= 7 && digits.length <= 13;
}

class PhoneInputField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool isAr;
  final bool isDark;
  final Color cardBorder;
  final Color inputBg;
  final Color textPrimary;
  final Color textMuted;
  final CountryCodeModel selectedCountry;
  final ValueChanged<CountryCodeModel> onCountryChanged;
  final bool isReadOnly;
  final String? Function(String?)? validator;

  const PhoneInputField({
    super.key,
    required this.controller,
    required this.label,
    required this.isAr,
    required this.isDark,
    required this.cardBorder,
    required this.inputBg,
    required this.textPrimary,
    required this.textMuted,
    required this.selectedCountry,
    required this.onCountryChanged,
    this.isReadOnly = false,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.cairo(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: inputBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: cardBorder),
          ),
          child: Row(
            textDirection: TextDirection.ltr,
            children: [
              // Country Code & Flag Badge (Clickable to change country)
              GestureDetector(
                onTap: isReadOnly
                    ? null
                    : () async {
                        final picked = await showCountryCodePickerSheet(
                          context: context,
                          isAr: isAr,
                          selected: selectedCountry,
                        );
                        if (picked != null) {
                          onCountryChanged(picked);
                        }
                      },
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 2),
                        decoration: BoxDecoration(
                          color:
                              const Color(0xFF006C35).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          selectedCountry.flag,
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.keyboard_arrow_down_rounded,
                          size: 16, color: textMuted),
                      const SizedBox(width: 6),
                      Text(
                        selectedCountry.dialCode,
                        style: GoogleFonts.cairo(
                          color: textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                width: 1,
                height: 24,
                color: cardBorder,
              ),
              Expanded(
                child: TextFormField(
                  controller: controller,
                  readOnly: isReadOnly,
                  keyboardType: TextInputType.phone,
                  validator: validator,
                  style: GoogleFonts.cairo(color: textPrimary, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: selectedCountry.hint,
                    hintStyle:
                        GoogleFonts.cairo(color: textMuted, fontSize: 13),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 14),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
