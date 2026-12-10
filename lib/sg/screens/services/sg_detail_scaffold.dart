import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_endpoints.dart';
import '../../data/sg_api.dart';
import '../../data/sg_models.dart';
import '../../theme/sg_theme.dart';
import '../../widgets/sg_cards.dart';
import '../../widgets/sg_widgets.dart';
import '../../i18n/sg_i18n.dart';

/// Full-bleed hero gallery with one big corner + glass back/share/save.
class SgHeroGallery extends StatefulWidget {
  final SgDetail d;
  final double height;
  final SgMood mood;
  const SgHeroGallery({super.key, required this.d, this.height = 420, this.mood = SgMood.sea});
  @override
  State<SgHeroGallery> createState() => _SgHeroGalleryState();
}

class _SgHeroGalleryState extends State<SgHeroGallery> {
  int page = 0;

  @override
  Widget build(BuildContext context) {
    final imgs = widget.d.gallery.isEmpty ? <String?>[widget.d.image] : widget.d.gallery;
    final top = MediaQuery.of(context).padding.top;
    return ClipRRect(
      borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(140)),
      child: SizedBox(
        height: widget.height,
        child: Stack(children: [
          PageView.builder(
            itemCount: imgs.length,
            onPageChanged: (i) => setState(() => page = i),
            itemBuilder: (_, i) => SgImage(url: imgs[i], mood: widget.mood, height: widget.height, width: double.infinity),
          ),
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.center,
                  colors: [Color(0x660E1A44), Color(0x000E1A44)],
                ),
              ),
              child: SizedBox.expand(),
            ),
          ),
          PositionedDirectional(
            top: top + 8,
            start: 16,
            end: 16,
            child: Row(children: [
              const SgBackButton(glass: true),
              const Spacer(),
              SgIconButton.glass(Icons.ios_share_rounded, tooltip: tr('مشاركة'), onTap: () {
                final url = '${ApiEndpoints.baseUrlB}/${widget.d.type}/${widget.d.s('slug') ?? widget.d.id}';
                SharePlus.instance.share(ShareParams(text: '${widget.d.title}\n$url'));
              }),
              const SizedBox(width: 8),
              SgWishButton(type: widget.d.type, id: widget.d.id, initial: widget.d.wishlisted, size: 44),
            ]),
          ),
          if (imgs.length > 1)
            Positioned(
              bottom: 16,
              right: 20,
              child: SgPill('${page + 1} / ${imgs.length}', bg: const Color(0x8C0E1A44), fg: Colors.white),
            ),
        ]),
      ),
    );
  }
}

/// Title block: tags, title, rating line.
class SgTitleBlock extends StatelessWidget {
  final SgDetail d;
  final List<Widget> tags;
  final String? extraMeta;
  const SgTitleBlock({super.key, required this.d, this.tags = const [], this.extraMeta});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (tags.isNotEmpty) ...[Wrap(spacing: 6, runSpacing: 6, children: tags), const SizedBox(height: 10)],
          Text(d.title, style: SG.display(27, height: 1.3)),
          const SizedBox(height: 6),
          Text.rich(TextSpan(style: SG.body(14, color: SG.muted), children: [
            if (d.reviewCount > 0) ...[
              TextSpan(text: '★ ${d.reviewScore.toStringAsFixed(1)}', style: SG.body(14, weight: FontWeight.w700)),
              TextSpan(text: trf(' · {0} تقييم', [d.reviewCount])),
            ] else
              TextSpan(text: tr('جديد على Sharm GO'), style: SG.body(14, weight: FontWeight.w700, color: SG.tealDark)),
            if (d.locationName != null) TextSpan(text: ' · ${d.locationName}'),
            if (extraMeta != null) TextSpan(text: ' · $extraMeta'),
          ])),
        ]),
      );
}

/// 2-col fact tiles (AppExperience).
class SgFactTiles extends StatelessWidget {
  final List<(String, String, bool)> facts; // label, value, highlight(teal)
  const SgFactTiles(this.facts, {super.key});

  @override
  Widget build(BuildContext context) {
    final f = facts.where((e) => e.$2.trim().isNotEmpty).toList();
    if (f.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: LayoutBuilder(builder: (context, c) {
        final w = (c.maxWidth - 10) / 2;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          for (final x in f)
            Container(
              width: w,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(color: x.$3 ? SG.tealSoft : SG.surface, borderRadius: BorderRadius.circular(18)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(x.$1, style: SG.body(12, color: x.$3 ? SG.tealDark : SG.muted, height: 1.3)),
                Text(x.$2, maxLines: 2, overflow: TextOverflow.ellipsis, style: SG.body(15, weight: FontWeight.w700, height: 1.35)),
              ]),
            ),
        ]);
      }),
    );
  }
}

class SgH2 extends StatelessWidget {
  final String text;
  const SgH2(this.text, {super.key});
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.fromLTRB(20, 28, 20, 10), child: Text(text, style: SG.display(21)));
}

class SgAbout extends StatefulWidget {
  final String title;
  final String text;
  const SgAbout({super.key, required this.title, required this.text});
  @override
  State<SgAbout> createState() => _SgAboutState();
}

class _SgAboutState extends State<SgAbout> {
  bool open = false;
  @override
  Widget build(BuildContext context) {
    if (widget.text.isEmpty) return const SizedBox.shrink();
    final long = widget.text.length > 260;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SgH2(widget.title),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Text(widget.text,
            maxLines: open || !long ? null : 5,
            overflow: open || !long ? null : TextOverflow.fade,
            style: SG.body(15, color: SG.text2, height: 1.8)),
      ),
      if (long)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: TextButton(onPressed: () => setState(() => open = !open), child: Text(open ? tr('أقل') : tr('اقرا أكتر'))),
        ),
    ]);
  }
}

/// "يومك خطوة بخطوة" timeline from itinerary[].
class SgTimeline extends StatelessWidget {
  final List<Map<String, dynamic>> steps;
  const SgTimeline(this.steps, {super.key});

  @override
  Widget build(BuildContext context) {
    if (steps.isEmpty) return const SizedBox.shrink();
    const dots = [SG.blue, SG.teal, SG.purple];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SgH2(tr('يومك خطوة بخطوة')),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(children: [
          for (var i = 0; i < steps.length; i++)
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: 22,
                  child: Column(children: [
                    Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: dots[i % 3],
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                        boxShadow: const [BoxShadow(color: SG.line, spreadRadius: 1)],
                      ),
                    ),
                    if (i < steps.length - 1) Expanded(child: Container(width: 2, color: SG.line)),
                  ]),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (sgStr(steps[i]['title']) != null)
                        Text(sgStr(steps[i]['title'])!, style: SG.body(12, weight: FontWeight.w800, color: SG.muted, height: 1.3)),
                      Text(sgStr(steps[i]['desc']) ?? sgStr(steps[i]['title']) ?? '',
                          style: SG.body(16, weight: FontWeight.w700, height: 1.35)),
                      if (sgStr(steps[i]['content']) != null)
                        Text(sgPlain(sgStr(steps[i]['content'])), style: SG.body(13, color: SG.muted)),
                    ]),
                  ),
                ),
              ]),
            ),
        ]),
      ),
    ]);
  }
}

class SgIncludes extends StatelessWidget {
  final List<String> include;
  final List<String> exclude;
  const SgIncludes({super.key, required this.include, required this.exclude});

  @override
  Widget build(BuildContext context) {
    if (include.isEmpty && exclude.isEmpty) return const SizedBox.shrink();
    Widget box(String title, List<String> rows, bool yes) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: yes ? SG.tealSoft : SG.surface, borderRadius: BorderRadius.circular(22)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: SG.display(16, weight: FontWeight.w800)),
              const SizedBox(height: 8),
              for (final r in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: yes
                      ? SgCheckLine(r, color: SG.navy, weight: FontWeight.w400)
                      : Text('– $r', style: SG.body(13, color: SG.text2, height: 1.45)),
                ),
            ]),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (include.isNotEmpty) box(tr('متضمن'), include, true),
          if (include.isNotEmpty && exclude.isNotEmpty) const SizedBox(width: 10),
          if (exclude.isNotEmpty) box(tr('مش متضمن'), exclude, false),
        ]),
      ),
    );
  }
}

/// Meeting point / location: dotted "map" tile with address + open in Maps.
class SgMapTile extends StatelessWidget {
  final SgDetail d;
  final String title;
  const SgMapTile({super.key, required this.d, this.title = 'نقطة التحرك'});

  @override
  Widget build(BuildContext context) {
    final addr = d.address ?? d.locationName;
    if (addr == null && d.lat == null) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SgH2(tr(title)),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: GestureDetector(
          onTap: () {
            final q = d.lat != null && d.lng != null ? '${d.lat},${d.lng}' : Uri.encodeComponent(addr ?? '');
            launchUrl(Uri.parse('https://www.google.com/maps/search/?api=1&query=$q'), mode: LaunchMode.externalApplication);
          },
          child: Container(
            height: d.lat != null && d.lng != null ? 190 : 150,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: SG.tealSoft,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFD3EEF1)),
            ),
            child: Stack(children: [
              if (d.lat != null && d.lng != null)
                Positioned.fill(
                  child: IgnorePointer(
                    // Static preview; tapping the card opens the full map app.
                    child: FlutterMap(
                      options: MapOptions(
                        initialCenter: LatLng(d.lat!, d.lng!),
                        initialZoom: 14,
                        interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                      ),
                      children: [
                        TileLayer(
                          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.sharmgo.app',
                        ),
                        MarkerLayer(markers: [
                          Marker(
                            point: LatLng(d.lat!, d.lng!),
                            width: 44,
                            height: 44,
                            alignment: Alignment.topCenter,
                            child: const Icon(Icons.location_on_rounded, size: 44, color: SG.purple),
                          ),
                        ]),
                      ],
                    ),
                  ),
                )
              else ...[
                Positioned.fill(child: CustomPaint(painter: _DotsPainter())),
                const Center(child: Icon(Icons.location_on_rounded, size: 40, color: SG.purple)),
              ],
              PositionedDirectional(
                bottom: 12,
                start: 12,
                end: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                  child: Row(children: [
                    Expanded(child: Text(addr ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(13, weight: FontWeight.w700))),
                    Text(tr('افتح الخريطة ↗'), style: SG.body(12, weight: FontWeight.w700, color: SG.blue)),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    ]);
  }
}

class _DotsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0x2400338D);
    for (double x = 11; x < size.width; x += 22) {
      for (double y = 11; y < size.height; y += 22) {
        canvas.drawCircle(Offset(x, y), 1.1, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Navy review card with one big corner (first real review).
class SgReviewCard extends StatelessWidget {
  final SgDetail d;
  const SgReviewCard({super.key, required this.d});

  @override
  Widget build(BuildContext context) {
    final r = d.reviews.firstOrNull;
    if (r == null) return const SizedBox.shrink();
    final author = sgMap(r['author']);
    final name = sgStr(author['name']) ?? sgStr(author['first_name']) ?? sgStr(r['author_name']) ?? tr('ضيف');
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: SG.navy,
          borderRadius: BorderRadius.only(
              topLeft: Radius.circular(24), topRight: Radius.circular(24), bottomRight: Radius.circular(24), bottomLeft: Radius.circular(80)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('تقييم من حجز فعلي'), style: SG.body(12, weight: FontWeight.w700, color: SG.teal)),
          const SizedBox(height: 8),
          Text('"${sgPlain(sgStr(r['content']))}"', style: SG.body(17, weight: FontWeight.w500, color: Colors.white, height: 1.6)),
          const SizedBox(height: 10),
          Text('$name · ★ ${sgNum(r['rate_number']) ?? ''}', style: SG.body(13, color: SG.onDark)),
          if (d.reviewCount > 1) Text(trf('{0} تقييم', [d.reviewCount]), style: SG.body(13, weight: FontWeight.w700, color: const Color(0xFF7FE3EA))),
        ]),
      ),
    );
  }
}

/// Policies / FAQ accordions.
class SgPolicies extends StatelessWidget {
  final List<(String, String)> rows;
  final String title;
  const SgPolicies(this.rows, {super.key, this.title = 'معلومات مهمة'});

  @override
  Widget build(BuildContext context) {
    final r = rows.where((e) => e.$1.isNotEmpty || e.$2.isNotEmpty).toList();
    if (r.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SgH2(tr(title)),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(children: [
          for (final x in r)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(border: Border.all(color: SG.line), borderRadius: BorderRadius.circular(18)),
              child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  shape: const RoundedRectangleBorder(),
                  title: Text(x.$1, style: SG.body(15, weight: FontWeight.w700)),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  expandedAlignment: AlignmentDirectional.centerStart,
                  children: [Text(sgPlain(x.$2), style: SG.body(14, color: SG.text2))],
                ),
              ),
            ),
        ]),
      ),
    ]);
  }
}

class SgRelated extends StatelessWidget {
  final SgDetail d;
  final String title;
  const SgRelated({super.key, required this.d, this.title = 'ممكن يعجبك كمان'});

  @override
  Widget build(BuildContext context) {
    final r = d.related;
    if (r.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 28),
      SgSectionHeader(tr(title)),
      const SizedBox(height: 14),
      SgRail(height: 262, itemCount: r.length, itemBuilder: (_, i) => SgRailCard(item: r[i], index: i)),
    ]);
  }
}

/// Common detail page: hero + title + [middle] + about + includes + map + reviews + related; fixed bottom bar.
class SgDetailPage extends StatelessWidget {
  final SgDetail d;
  final List<Widget> tags;
  final List<(String, String, bool)> facts;
  final List<Widget> booking;
  final String aboutTitle;
  final List<Widget> afterAbout;
  final Widget bottomBar;
  final String mapTitle;
  final SgMood mood;
  final String? extraMeta;
  const SgDetailPage({
    super.key,
    required this.d,
    required this.bottomBar,
    this.tags = const [],
    this.facts = const [],
    this.booking = const [],
    this.aboutTitle = 'عن التجربة',
    this.afterAbout = const [],
    this.mapTitle = 'المكان',
    this.mood = SgMood.sea,
    this.extraMeta,
  });

  @override
  Widget build(BuildContext context) {
    final policies = <(String, String)>[
      for (final p in d.policy) (sgStr(p['title']) ?? '', sgStr(p['content']) ?? ''),
      if (d.s('cancel_policy') != null) (tr('سياسة الإلغاء'), d.s('cancel_policy')!),
      if (d.s('terms_information') != null) (tr('الشروط'), d.s('terms_information')!),
      for (final f in d.faqs) (sgStr(f['title']) ?? '', sgStr(f['content']) ?? ''),
    ];
    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        SgHeroGallery(d: d, mood: mood),
        SgTitleBlock(d: d, tags: tags, extraMeta: extraMeta),
        SgFactTiles(facts),
        ...booking,
        if (SgEnquiryCard.supports(d.type)) SgEnquiryCard(d: d),
        SgAbout(title: tr(aboutTitle), text: d.content),
        ...afterAbout,
        SgIncludes(include: d.include, exclude: d.exclude),
        for (final t in d.terms)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.key, style: SG.display(16, weight: FontWeight.w800)),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [for (final x in t.value) SgTag(x, bg: SG.surface, fg: SG.navy)]),
            ]),
          ),
        SgMapTile(d: d, title: mapTitle),
        SgPolicies(policies),
        SgReviewCard(d: d),
        SgRelated(d: d),
        const SizedBox(height: 28),
      ]),
      bottomNavigationBar: bottomBar,
    );
  }
}


/// "Question before booking?" card → bottom-sheet form → POST /booking/addEnquiry.
class SgEnquiryCard extends StatelessWidget {
  final SgDetail d;
  const SgEnquiryCard({super.key, required this.d});

  static const _types = {'tour', 'space', 'hotel', 'boat', 'event', 'museum', 'car'};
  static bool supports(String type) => _types.contains(type);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
        child: Material(
          color: SG.surface,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => sgSheet(context, title: tr('اسأل قبل ما تحجز'), builder: (_) => _EnquiryForm(d: d)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                const Icon(Icons.chat_bubble_outline_rounded, color: SG.purple),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('عندك سؤال قبل ما تحجز؟'), style: SG.body(15, weight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(tr('ابعت استفسارك وهنرد عليك في أقرب وقت'), style: SG.body(12, color: SG.muted)),
                  ]),
                ),
                const Icon(Icons.chevron_left_rounded, color: SG.muted),
              ]),
            ),
          ),
        ),
      );
}

class _EnquiryForm extends ConsumerStatefulWidget {
  final SgDetail d;
  const _EnquiryForm({required this.d});
  @override
  ConsumerState<_EnquiryForm> createState() => _EnquiryFormState();
}

class _EnquiryFormState extends ConsumerState<_EnquiryForm> {
  final name = TextEditingController(), email = TextEditingController(), phone = TextEditingController(), msg = TextEditingController();
  bool busy = false;
  Map<String, dynamic> errors = {};

  @override
  void initState() {
    super.initState();
    // Signed-in customers don't retype their details.
    ref.read(sgMeProvider.future).then((m) {
      if (!mounted || m == null) return;
      final n = [sgStr(m['first_name']), sgStr(m['last_name'])].whereType<String>().join(' ').trim();
      if (name.text.isEmpty) name.text = n.isNotEmpty ? n : (sgStr(m['name']) ?? '');
      if (email.text.isEmpty) email.text = sgStr(m['email']) ?? '';
      if (phone.text.isEmpty) phone.text = sgStr(m['phone']) ?? '';
    }).catchError((_) {});
  }

  @override
  void dispose() {
    for (final c in [name, email, phone, msg]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _err(String k) {
    final v = errors['enquiry_$k'] ?? errors[k];
    if (v is List && v.isNotEmpty) return '${v.first}';
    return v?.toString();
  }

  Future<void> _send() async {
    setState(() {
      busy = true;
      errors = {};
    });
    try {
      final res = await ref.read(sgApiProvider).addEnquiry({
        'service_id': widget.d.id,
        'service_type': widget.d.type,
        'name': name.text.trim(),
        'email': email.text.trim(),
        'phone': phone.text.trim(),
        'message': msg.text.trim(),
      });
      if (!mounted) return;
      Navigator.of(context).pop();
      sgToast(context, sgStr(res['message']) ?? tr('استفسارك وصل، هنرد عليك قريب'));
    } on SgApiException catch (e) {
      if (!mounted) return;
      setState(() => errors = e.errors ?? {});
      if (e.errors == null || e.errors!.isEmpty) sgToast(context, e.message);
    } catch (_) {
      if (mounted) sgToast(context, tr('حصلت مشكلة، جرّب تاني'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _field(TextEditingController c, String label, String key, {TextInputType? type, int lines = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          keyboardType: type,
          minLines: lines,
          maxLines: lines,
          decoration: InputDecoration(labelText: label, errorText: _err(key)),
        ),
      );

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.d.title, style: SG.body(13, color: SG.muted)),
          const SizedBox(height: 12),
          _field(name, tr('الاسم'), 'name'),
          _field(email, tr('الإيميل'), 'email', type: TextInputType.emailAddress),
          _field(phone, tr('رقم الموبايل'), 'phone', type: TextInputType.phone),
          _field(msg, tr('سؤالك'), 'note', lines: 4),
          const SizedBox(height: 4),
          SgButton(tr('ابعت الاستفسار'), loading: busy, onPressed: busy ? null : _send),
        ]),
      );
}
