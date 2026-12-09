import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_endpoints.dart';
import '../../data/sg_api.dart';
import '../../data/sg_models.dart';
import '../../theme/sg_theme.dart';
import '../../widgets/sg_cards.dart';
import '../../widgets/sg_widgets.dart';
import '../../i18n/sg_i18n.dart';

final _allGuidesProvider = FutureProvider.autoDispose<SgPage<SgGuide>>((ref) => ref.watch(sgApiProvider).guides(limit: 50));

// ---------------------------------------------------------------------------
// Guides (AppGuides) — language tiles, 2-col grid
// ---------------------------------------------------------------------------
class SgGuidesScreen extends ConsumerStatefulWidget {
  const SgGuidesScreen({super.key});
  @override
  ConsumerState<SgGuidesScreen> createState() => _GuidesState();
}

class _GuidesState extends ConsumerState<SgGuidesScreen> {
  String lang = '';
  bool freeOnly = false, onlineOnly = false;

  @override
  Widget build(BuildContext context) {
    final res = ref.watch(_allGuidesProvider);
    final langs = [('', 'ALL', tr('كل اللغات')), ('ar', 'AR', tr('العربية')), ('en', 'EN', 'English'), ('ru', 'RU', 'Русский'), ('it', 'IT', 'Italiano'), ('de', 'DE', 'Deutsch')];
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
          SgTopBar(title: tr('المرشدين'), subtitle: res.hasValue ? trf('{0} مرشد مرخّص', [res.value!.total]) : null),
          SizedBox(
            height: 86,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              itemCount: langs.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final l = langs[i];
                final sel = lang == l.$1;
                return GestureDetector(
                  onTap: () => setState(() => lang = l.$1),
                  child: Container(
                    width: 84,
                    decoration: BoxDecoration(
                      color: sel ? SG.purpleSoft : SG.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: sel ? SG.purple : Colors.transparent, width: 1.6),
                    ),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(l.$2, style: SG.display(17, color: sel ? SG.purple : SG.navy)),
                      Text(l.$3, style: SG.body(11, color: SG.muted)),
                    ]),
                  ),
                );
              },
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Row(children: [
              SgChip(tr('استشارة مجانية'), active: freeOnly, onTap: () => setState(() => freeOnly = !freeOnly)),
              const SizedBox(width: 8),
              SgChip(tr('أونلاين'), active: onlineOnly, onTap: () => setState(() => onlineOnly = !onlineOnly)),
            ]),
          ),
          res.when(
            loading: () => const SgLoading(),
            error: (e, _) => SgError(error: e, onRetry: () => ref.invalidate(_allGuidesProvider)),
            data: (p) {
              final list = p.items
                  .where((g) => lang.isEmpty || g.languages.contains(lang))
                  .where((g) => !freeOnly || g.freeConsultation)
                  .where((g) => !onlineOnly || g.tourType == 'online' || g.tourType == 'both')
                  .toList();
              if (list.isEmpty) return SgEmpty(icon: Icons.record_voice_over_rounded, title: tr('مفيش مرشدين بالفلتر ده'));
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: GridView.builder(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: list.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, mainAxisExtent: 258),
                  itemBuilder: (_, i) => _GuideCard(list[i], i),
                ),
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: SgCardBox(
              color: SG.navy,
              border: false,
              radius: SG.signature(24, 70),
              onTap: () => launchUrl(Uri.parse('${ApiEndpoints.baseUrlB}/page/become-a-vendor'), mode: LaunchMode.inAppBrowserView),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('إنت مرشد مرخّص؟'), style: SG.display(17, color: Colors.white)),
                    Text(tr('انضم لـ Sharm GO واستقبل حجوزات بلغتك.'), style: SG.body(13, color: SG.onDark)),
                  ]),
                ),
                SgPill(tr('سجّل'), bg: SG.teal, fg: SG.navy, fontSize: 13),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

class _GuideCard extends StatelessWidget {
  final SgGuide g;
  final int i;
  const _GuideCard(this.g, this.i);
  @override
  Widget build(BuildContext context) {
    final mode = g.tourType == 'both' ? tr('حضوري + أونلاين') : (g.tourType == 'online' ? tr('أونلاين') : tr('حضوري'));
    return SgCardBox(
      padding: const EdgeInsets.all(10),
      onTap: () => context.push('/guide/${g.uuid ?? g.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SgImage(
          url: g.avatar,
          mood: const [SgMood.warm, SgMood.stone, SgMood.dawn, SgMood.lagoon][i % 4],
          height: 130,
          borderRadius: i.isEven ? SG.signature(18, 50) : BorderRadius.circular(18),
          child: Stack(children: [PositionedDirectional(top: 8, start: 8, child: SgPill(tr('مرخّص'), fontSize: 11, icon: Icons.verified_rounded))]),
        ),
        const SizedBox(height: 8),
        Text(mode, style: SG.body(11, weight: FontWeight.w700, color: SG.tealDark, height: 1.2)),
        Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(15, weight: FontWeight.w700, height: 1.35)),
        Text(g.languagesLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(12, color: SG.muted, height: 1.3)),
        const Spacer(),
        Text.rich(TextSpan(style: SG.body(12, color: SG.muted), children: [
          TextSpan(text: tr('من ')),
          TextSpan(text: g.displayPrice ?? sgMoney(g.pricePerHour), style: SG.display(15)),
          TextSpan(text: tr(' /ساعة')),
        ])),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Guide profile (AppGuideProfile) — facts, places, book via a museum visit
// ---------------------------------------------------------------------------
class SgGuideProfileScreen extends ConsumerWidget {
  final String id;
  const SgGuideProfileScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final res = ref.watch(sgGuideDetailProvider(id));
    return Scaffold(
      body: res.when(
        loading: () => const SgLoading(height: double.infinity),
        error: (e, _) => SafeArea(child: Column(children: [const SgTopBar(title: ''), SgError(error: e, onRetry: () => ref.invalidate(sgGuideDetailProvider(id)))])),
        data: (j) {
          final g = SgGuide.fromJson(j);
          final museums = sgList(j['museums']).map((e) => SgItem.fromJson(e, 'museum')).toList();
          final since = DateTime.tryParse(sgStr(j['year_started_working']) ?? '');
          final years = since == null ? null : DateTime.now().year - since.year;
          final top = MediaQuery.of(context).padding.top;
          return ListView(padding: EdgeInsets.zero, children: [
            SgImage(
              url: sgStr(j['banner_url']),
              mood: SgMood.dawn,
              height: 240,
              borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(110)),
              child: Stack(children: [PositionedDirectional(top: top + 8, start: 16, child: const SgBackButton(glass: true))]),
            ),
            Transform.translate(
              offset: const Offset(0, -44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: SgAvatar(url: g.avatar, size: 88),
                  ),
                  const SizedBox(height: 8),
                  SgTag(tr('مرخّص'), icon: Icons.verified_rounded),
                  const SizedBox(height: 6),
                  Text(g.name, style: SG.display(26)),
                  Text(
                    [g.guideType == 'company' ? tr('شركة') : tr('مرشد فرد'), g.tourType == 'both' ? tr('حضوري وأونلاين') : (g.tourType == 'online' ? tr('أونلاين') : tr('حضوري')), if (g.city != null) g.city!].join(' · '),
                    style: SG.body(14, color: SG.muted),
                  ),
                  const SizedBox(height: 14),
                  SgFactsGrid([
                    SgFact(icon: Icons.translate_rounded, label: tr('اللغات'), value: g.languagesLabel),
                    if (years != null && years > 0) SgFact(icon: Icons.workspace_premium_rounded, label: tr('الخبرة'), value: trf('{0} سنة', [years])),
                    SgFact(icon: Icons.payments_outlined, label: tr('الساعة'), value: g.displayPrice ?? sgMoney(g.pricePerHour)),
                  ]),
                  if (sgStr(j['description']) != null) ...[
                    const SizedBox(height: 20),
                    Text(tr('عنه'), style: SG.display(20)),
                    const SizedBox(height: 6),
                    Text(sgPlain(sgStr(j['description'])), style: SG.body(15, color: SG.text2, height: 1.8)),
                  ],
                  if (g.freeConsultation) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: SG.tealSoft, borderRadius: BorderRadius.circular(18)),
                      child: Row(children: [
                        const Icon(Icons.chat_bubble_outline_rounded, color: SG.tealDark),
                        const SizedBox(width: 10),
                        Expanded(child: Text(tr('استشارة مجانية قبل الحجز'), style: SG.body(14, weight: FontWeight.w700, color: SG.tealDark))),
                      ]),
                    ),
                  ],
                  if (museums.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    Text(tr('بيرشدك في'), style: SG.display(20)),
                    Text(tr('اختار المكان واحجز الزيارة مع المرشد.'), style: SG.body(13, color: SG.muted)),
                    const SizedBox(height: 10),
                    for (var i = 0; i < museums.length; i++)
                      SgRowCard(item: museums[i], index: i, trailing: const Icon(Icons.chevron_right_rounded, color: SG.muted)),
                  ],
                ]),
              ),
            ),
          ]);
        },
      ),
      bottomNavigationBar: res.valueOrNull == null
          ? null
          : Builder(builder: (context) {
              final j = res.value!;
              final museums = sgList(j['museums']);
              return SgBottomBar(
                caption: tr('من'),
                price: trf('{0} / ساعة', [sgStr(j['display_price_per_hour']) ?? sgMoney(sgNum(j['price_per_hour']))]),
                cta: tr('احجز المرشد'),
                onPressed: museums.isEmpty
                    ? () => launchUrl(Uri.parse(trf('https://wa.me/201112527111?text={0}', [Uri.encodeComponent(trf('عايز أحجز المرشد {0}', [sgStr(j['name'])]))])),
                        mode: LaunchMode.externalApplication)
                    : () => context.push(sgItemPath('museum', sgInt(museums.first['id']))),
              );
            }),
    );
  }
}

// ---------------------------------------------------------------------------
// Visa (AppVisa) — type radio, 4 steps, documents checklist
// ---------------------------------------------------------------------------
class SgVisaScreen extends ConsumerStatefulWidget {
  const SgVisaScreen({super.key});
  @override
  ConsumerState<SgVisaScreen> createState() => _VisaState();
}

class _VisaState extends ConsumerState<SgVisaScreen> {
  int? sel;

  @override
  Widget build(BuildContext context) {
    final res = ref.watch(sgSearchProvider(const SgQuery('visa', {}, 20)));
    final items = res.valueOrNull?.items ?? const <SgItem>[];
    final chosen = items.where((e) => e.id == sel).firstOrNull ?? items.firstOrNull;
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          SgTopBar(title: tr('التأشيرات')),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(tr('تأشيرتك لمصر..\nمن غير طوابير.'), style: SG.display(28, height: 1.25)),
              const SizedBox(height: 18),
              Text(tr('اختار التأشيرة'), style: SG.display(18)),
              const SizedBox(height: 10),
              if (res.isLoading)
                const SgLoading(height: 120)
              else if (res.hasError)
                SgError(error: res.error, onRetry: () => ref.invalidate(sgSearchProvider))
              else if (items.isEmpty)
                SgEmpty(title: tr('مفيش تأشيرات متاحة دلوقتي'))
              else
                for (final v in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SgSelectTile(
                      selected: chosen?.id == v.id,
                      onTap: () => setState(() => sel = v.id),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text(v.title, style: SG.body(15, weight: FontWeight.w700))),
                          Text(sgMoney(v.finalPrice), style: SG.display(16)),
                        ]),
                        if (v.content.isNotEmpty) Text(v.content, maxLines: 2, overflow: TextOverflow.ellipsis, style: SG.body(12, color: SG.muted)),
                      ]),
                    ),
                  ),
              const SizedBox(height: 18),
              Text(tr('4 خطوات'), style: SG.display(18)),
              const SizedBox(height: 10),
              for (final s in [
                ('1', tr('بياناتك'), tr('الاسم والجنسية وتاريخ السفر')),
                ('2', tr('ارفع المستندات'), tr('من الموبايل في دقيقة')),
                ('3', tr('ادفع'), tr('مع باقي سلة رحلاتك')),
                ('4', tr('تابع واستلم'), tr('التأشيرة توصلك على الإيميل')),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(children: [
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: SG.purpleSoft, shape: BoxShape.circle),
                      child: Text(s.$1, style: SG.display(15, color: SG.purple)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s.$2, style: SG.body(15, weight: FontWeight.w700, height: 1.3)),
                        Text(s.$3, style: SG.body(12, color: SG.muted, height: 1.3)),
                      ]),
                    ),
                  ]),
                ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: SG.surface, borderRadius: BorderRadius.circular(22)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('جهّز المستندات دي'), style: SG.display(16)),
                  const SizedBox(height: 8),
                  for (final d in [tr('صورة الباسبور (صالح 6 شهور+)'), tr('صورة شخصية بخلفية بيضا'), tr('حجز الفندق أو العنوان')])
                    Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('• $d', style: SG.body(14, color: SG.text2))),
                ]),
              ),
              const SizedBox(height: 10),
              Text(tr('إحنا بنساعدك تقدّم الطلب؛ القرار النهائي للجهات المصرية المختصة.'), style: SG.body(12, color: SG.muted)),
            ]),
          ),
        ]),
      ),
      bottomNavigationBar: chosen == null
          ? null
          : SgBottomBar(
              caption: chosen.title,
              price: sgMoney(chosen.finalPrice),
              cta: tr('ابدأ الطلب'),
              onPressed: () => sgOpenItem(context, chosen),
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// Search across services (not designed — built with the same components)
// ---------------------------------------------------------------------------
class SgSearchScreen extends ConsumerStatefulWidget {
  final String? type;
  const SgSearchScreen({super.key, this.type});
  @override
  ConsumerState<SgSearchScreen> createState() => _SearchState();
}

class _SearchState extends ConsumerState<SgSearchScreen> {
  final q = TextEditingController();
  Timer? debounce;
  String term = '';

  static const types = ['tour', 'hotel', 'space', 'boat', 'event', 'museum', 'car'];

  @override
  void dispose() {
    debounce?.cancel();
    q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.type != null ? [widget.type!] : types;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Row(children: [
              const SgBackButton(),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: q,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(hintText: tr('رايح فين النهارده؟'), prefixIcon: Icon(Icons.search_rounded)),
                  onChanged: (v) {
                    debounce?.cancel();
                    debounce = Timer(const Duration(milliseconds: 400), () => setState(() => term = v.trim()));
                  },
                  onSubmitted: (v) => setState(() => term = v.trim()),
                ),
              ),
            ]),
          ),
          Expanded(
            child: term.length < 2
                ? ListView(padding: const EdgeInsets.all(20), children: [
                    Text(tr('دوّر في'), style: SG.body(13, weight: FontWeight.w700, color: SG.muted)),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final s in [tr('رأس محمد'), tr('سفاري'), tr('يخت'), tr('غطس'), tr('خليج نعمة'), tr('دهب'), tr('سانت كاترين')])
                        SgChip(s, onTap: () {
                          q.text = s;
                          setState(() => term = s);
                        }),
                    ]),
                  ])
                : ListView(padding: const EdgeInsets.only(bottom: 32), children: [
                    for (final t in list) _SearchGroup(type: t, term: term),
                    _NoResults(types: list, term: term),
                  ]),
          ),
        ]),
      ),
    );
  }
}

class _SearchGroup extends ConsumerWidget {
  final String type, term;
  const _SearchGroup({required this.type, required this.term});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(sgSearchProvider(SgQuery(type, {'service_name': term}, 6)));
    return p.when(
      loading: () => const SizedBox(height: 4, child: LinearProgressIndicator(color: SG.purple, backgroundColor: Colors.transparent)),
      error: (_, __) => const SizedBox.shrink(),
      data: (page) => page.items.isEmpty
          ? const SizedBox.shrink()
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(height: 18),
              SgSectionHeader(sgTypeNames[type] ?? type, subtitle: trf('{0} نتيجة', [page.total])),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(children: [for (var i = 0; i < page.items.length; i++) SgRowCard(item: page.items[i], index: i)]),
              ),
            ]),
    );
  }
}

class _NoResults extends ConsumerWidget {
  final List<String> types;
  final String term;
  const _NoResults({required this.types, required this.term});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pages = types.map((t) => ref.watch(sgSearchProvider(SgQuery(t, {'service_name': term}, 6)))).toList();
    if (pages.any((p) => p.isLoading)) return const SizedBox.shrink();
    if (pages.any((p) => (p.valueOrNull?.items.length ?? 0) > 0)) return const SizedBox.shrink();
    return SgEmpty(icon: Icons.search_off_rounded, title: trf('مفيش نتايج لـ "{0}"', [term]), message: tr('جرّب كلمة تانية أو اسم منطقة.'));
  }
}
