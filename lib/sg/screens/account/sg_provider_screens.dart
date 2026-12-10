import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../data/sg_api.dart';
import '../../data/sg_models.dart';
import '../../i18n/sg_i18n.dart';
import '../../theme/sg_theme.dart';
import '../../widgets/sg_widgets.dart';

// Provider tools — for vendors, guides and admins. Scan guests' ticket QR
// codes to check them in, and see attendance per service and day. The server
// only ever returns tickets of this provider's own bookings.

String _day(DateTime? d) {
  if (d == null) return '';
  final now = DateTime.now();
  final diff = DateTime(d.year, d.month, d.day).difference(DateTime(now.year, now.month, now.day)).inDays;
  if (diff == 0) return tr('النهارده');
  if (diff == 1) return tr('بكرة');
  if (diff == -1) return tr('امبارح');
  return sgDateLabel(d);
}

class SgProviderHomeScreen extends ConsumerWidget {
  const SgProviderHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final top = MediaQuery.of(context).padding.top;
    final res = ref.watch(sgAttendanceProvider);
    final list = res.value ?? const <SgAttendance>[];
    final today = list.where((a) => a.date != null && sgDate(a.date!) == sgDate(DateTime.now()));
    final todayTotal = today.fold<int>(0, (s, a) => s + a.total);
    final todayIn = today.fold<int>(0, (s, a) => s + a.scanned);

    return RefreshIndicator(
      color: SG.purple,
      onRefresh: () async => ref.invalidate(sgAttendanceProvider),
      child: ListView(padding: EdgeInsets.fromLTRB(20, top + 8, 20, 32), children: [
        Row(children: [
          const SgBackButton(),
          const SizedBox(width: 12),
          Expanded(child: Text(tr('أدوات مقدم الخدمة'), style: SG.display(22))),
        ]),
        const SizedBox(height: 18),
        // Scan CTA
        Material(
          color: SG.navy,
          borderRadius: SG.signature(30, 100),
          child: InkWell(
            borderRadius: SG.signature(30, 100),
            onTap: () async {
              await context.push('/provider/scan');
              ref.invalidate(sgAttendanceProvider);
            },
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('امسح تذكرة'), style: SG.display(24, color: Colors.white)),
                    const SizedBox(height: 4),
                    Text(tr('وجّه الكاميرا على QR الضيف — هنقولك فورًا لو التذكرة سليمة ونسجّل دخوله.'),
                        style: SG.body(13, color: SG.onDark, height: 1.5)),
                  ]),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(color: SG.teal, borderRadius: BorderRadius.circular(24)),
                  child: const Icon(Icons.qr_code_scanner_rounded, size: 38, color: SG.navy),
                ),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(children: [
          _Stat('$todayIn', tr('حضروا النهارده'), SG.tealSoft, SG.tealDark),
          const SizedBox(width: 10),
          _Stat('${todayTotal - todayIn}', tr('لسه مجوش'), SG.warningSoft, SG.warning),
          const SizedBox(width: 10),
          _Stat('$todayTotal', tr('تذاكر النهارده'), SG.purpleSoft, SG.purple),
        ]),
        const SizedBox(height: 24),
        Text(tr('الحضور حسب الفعالية'), style: SG.display(20)),
        Text(tr('من امبارح ولقدام'), style: SG.body(13, color: SG.muted)),
        const SizedBox(height: 12),
        if (res.isLoading && list.isEmpty)
          const SgLoading()
        else if (res.hasError)
          SgError(error: res.error, onRetry: () => ref.invalidate(sgAttendanceProvider))
        else if (list.isEmpty)
          SgEmpty(
            icon: Icons.event_seat_outlined,
            title: tr('مفيش تذاكر مدفوعة لسه'),
            message: tr('أول ما حد يحجز فعالية أو رحلة عندك هتلاقي الحضور هنا.'),
          )
        else
          for (final a in list) _AttendanceCard(a),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value, label;
  final Color bg, fg;
  const _Stat(this.value, this.label, this.bg, this.fg);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(18)),
          child: Column(children: [
            Text(value, style: SG.display(22, color: fg)),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(11, weight: FontWeight.w700, color: fg)),
          ]),
        ),
      );
}

class _AttendanceCard extends StatelessWidget {
  final SgAttendance a;
  const _AttendanceCard(this.a);

  @override
  Widget build(BuildContext context) {
    final pct = a.total == 0 ? 0.0 : a.scanned / a.total;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SgCardBox(
        padding: const EdgeInsets.all(12),
        onTap: () => context.push(Uri(path: '/provider/attendance', queryParameters: {
          'type': a.type,
          'id': '${a.objectId}',
          'date': a.date == null ? '' : sgDate(a.date!),
          'title': a.title,
        }).toString()),
        child: Row(children: [
          SgImage(url: a.image, mood: SgMoodGradient.forType(a.type, 0), width: 58, height: 58, borderRadius: BorderRadius.circular(16)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(15, weight: FontWeight.w700)),
              Text('${sgTypeSingular[a.type] ?? ''} · ${_day(a.date)}', style: SG.body(12, color: SG.muted)),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: LinearProgressIndicator(value: pct, minHeight: 7, backgroundColor: SG.line, color: SG.teal),
              ),
            ]),
          ),
          const SizedBox(width: 12),
          Column(children: [
            Text('${a.scanned}/${a.total}', textDirection: TextDirection.ltr, style: SG.display(18)),
            Text(tr('حضور'), style: SG.body(11, color: SG.muted)),
          ]),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Scanner
// ---------------------------------------------------------------------------
class SgScannerScreen extends ConsumerStatefulWidget {
  const SgScannerScreen({super.key});
  @override
  ConsumerState<SgScannerScreen> createState() => _ScannerState();
}

class _ScannerState extends ConsumerState<SgScannerScreen> {
  final controller = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates, formats: const [BarcodeFormat.qrCode]);
  bool busy = false;
  int checkedIn = 0;
  SgScanResult? last;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture cap) async {
    final raw = cap.barcodes.firstOrNull?.rawValue;
    if (busy || raw == null || raw.isEmpty) return;
    setState(() => busy = true);
    await controller.stop();
    final r = await ref.read(sgApiProvider).scanTicket(raw);
    if (!mounted) return;
    if (r.ok) {
      HapticFeedback.mediumImpact();
      checkedIn++;
    } else {
      HapticFeedback.heavyImpact();
    }
    setState(() => last = r);
    await sgSheet<void>(context, title: '', builder: (_) => _ResultSheet(r));
    if (!mounted) return;
    setState(() => busy = false);
    await controller.start();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final size = MediaQuery.of(context).size.width * .7;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        Positioned.fill(
          child: MobileScanner(
            controller: controller,
            onDetect: _onDetect,
            errorBuilder: (_, e) => Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  e.errorCode == MobileScannerErrorCode.permissionDenied
                      ? tr('محتاجين إذن الكاميرا عشان نمسح التذاكر. فعّله من إعدادات الموبايل.')
                      : tr('الكاميرا مش متاحة دلوقتي.'),
                  textAlign: TextAlign.center,
                  style: SG.body(15, color: Colors.white),
                ),
              ),
            ),
          ),
        ),
        // Frame
        Center(
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: busy ? SG.purple : SG.teal, width: 4),
            ),
            child: busy ? const Center(child: CircularProgressIndicator(color: Colors.white)) : null,
          ),
        ),
        PositionedDirectional(
          top: top + 10,
          start: 16,
          end: 16,
          child: Row(children: [
            const SgBackButton(glass: true),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(color: const Color(0xCC0E1A44), borderRadius: BorderRadius.circular(99)),
              child: Text(trf('سجّلت {0} دخول', [checkedIn]), style: SG.body(13, weight: FontWeight.w700, color: Colors.white)),
            ),
            const Spacer(),
            ValueListenableBuilder(
              valueListenable: controller,
              builder: (_, state, __) => SgIconButton.glass(
                state.torchState == TorchState.on ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                tooltip: tr('الفلاش'),
                onTap: () => controller.toggleTorch(),
              ),
            ),
          ]),
        ),
        PositionedDirectional(
          start: 24,
          end: 24,
          bottom: MediaQuery.of(context).padding.bottom + 32,
          child: Column(children: [
            Text(tr('وجّه الكاميرا على QR التذكرة'), textAlign: TextAlign.center, style: SG.display(18, color: Colors.white)),
            const SizedBox(height: 4),
            Text(tr('كل فرد ليه تذكرة — امسح تذكرة كل واحد'),
                textAlign: TextAlign.center, style: SG.body(13, color: SG.onDark)),
          ]),
        ),
      ]),
    );
  }
}

class _ResultSheet extends StatelessWidget {
  final SgScanResult r;
  const _ResultSheet(this.r);

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon, title) = r.ok
        ? (SG.tealSoft, SG.tealDark, Icons.check_circle_rounded, tr('تذكرة سليمة · اتسجل الدخول'))
        : switch (r.code) {
            'already_scanned' => (SG.warningSoft, SG.warning, Icons.history_rounded, tr('التذكرة دي اتمسحت قبل كده')),
            'not_yours' => (SG.dangerSoft, SG.danger, Icons.block_rounded, tr('التذكرة دي لمقدم خدمة تاني')),
            'not_paid' => (SG.dangerSoft, SG.danger, Icons.money_off_rounded, tr('الحجز ده مش مدفوع')),
            _ => (SG.dangerSoft, SG.danger, Icons.cancel_rounded, tr('تذكرة غير صالحة')),
          };
    final t = r.ticket;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: bg, borderRadius: SG.signature(26, 80)),
          child: Column(children: [
            Icon(icon, size: 64, color: fg),
            const SizedBox(height: 8),
            Text(title, textAlign: TextAlign.center, style: SG.display(21, color: fg)),
            if (r.message.isNotEmpty && !r.ok) ...[
              const SizedBox(height: 4),
              Text(r.message, textAlign: TextAlign.center, style: SG.body(13, color: fg)),
            ],
          ]),
        ),
        if (t != null) ...[
          const SizedBox(height: 14),
          for (final row in [
            (tr('الاسم'), t.name.isEmpty ? '—' : t.name),
            if (t.label.isNotEmpty) (tr('نوع التذكرة'), t.label),
            (tr('الخدمة'), t.title),
            if (t.start != null) (tr('اليوم'), sgDateLabel(t.start!)),
            (tr('رقم الحجز'), '#${t.code}'),
            if (t.scannedAt != null) (tr('وقت الدخول'), '${t.scannedAt!.hour.toString().padLeft(2, '0')}:${t.scannedAt!.minute.toString().padLeft(2, '0')}'),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                SizedBox(width: 100, child: Text(row.$1, style: SG.body(13, color: SG.muted))),
                Expanded(child: Text(row.$2, style: SG.body(14, weight: FontWeight.w700))),
              ]),
            ),
        ],
        const SizedBox(height: 16),
        SgButton(tr('امسح التذكرة اللي بعدها'), icon: Icons.qr_code_scanner_rounded, onPressed: () => Navigator.pop(context)),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Guest list for one service + day
// ---------------------------------------------------------------------------
class SgAttendanceListScreen extends ConsumerStatefulWidget {
  final String type, date, title;
  final int objectId;
  const SgAttendanceListScreen({super.key, required this.type, required this.objectId, required this.date, required this.title});
  @override
  ConsumerState<SgAttendanceListScreen> createState() => _ListState();
}

class _ListState extends ConsumerState<SgAttendanceListScreen> {
  String filter = '';
  String q = '';
  Timer? _debounce;
  late Future<SgPage<SgTicket>> future = _load();

  Future<SgPage<SgTicket>> _load() => ref.read(sgApiProvider).vendorTickets({
        'object_model': widget.type,
        'object_id': widget.objectId,
        'date': widget.date,
        'scanned': filter,
        'q': q,
      });

  void _reload() => setState(() => future = _load());

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return RefreshIndicator(
      color: SG.purple,
      onRefresh: () async => _reload(),
      child: ListView(padding: EdgeInsets.fromLTRB(20, top + 8, 20, 32), children: [
        Row(children: [
          const SgBackButton(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.display(20)),
              if (widget.date.isNotEmpty) Text(_day(DateTime.tryParse(widget.date)), style: SG.body(13, color: SG.muted)),
            ]),
          ),
          SgIconButton(Icons.qr_code_scanner_rounded, bg: SG.teal, tooltip: tr('امسح تذكرة'), onTap: () async {
            await context.push('/provider/scan');
            _reload();
          }),
        ]),
        const SizedBox(height: 14),
        TextField(
          onChanged: (v) {
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 400), () {
              q = v.trim();
              _reload();
            });
          },
          decoration: InputDecoration(hintText: tr('دوّر بالاسم أو رقم الحجز'), prefixIcon: const Icon(Icons.search_rounded)),
        ),
        const SizedBox(height: 10),
        Row(children: [
          for (final f in [('', tr('الكل')), ('1', tr('حضروا')), ('0', tr('لسه'))])
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: SgChip(f.$2, height: 34, softActive: true, active: filter == f.$1, onTap: () {
                filter = f.$1;
                _reload();
              }),
            ),
        ]),
        const SizedBox(height: 14),
        FutureBuilder<SgPage<SgTicket>>(
          future: future,
          builder: (_, snap) {
            if (snap.hasError) return SgError(error: snap.error, onRetry: _reload);
            if (!snap.hasData) return const SgLoading();
            final list = snap.data!.items;
            if (list.isEmpty) return SgEmpty(icon: Icons.people_outline_rounded, title: tr('مفيش ضيوف هنا'));
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(trf('{0} تذكرة', [snap.data!.total]), style: SG.body(13, weight: FontWeight.w700, color: SG.muted)),
              const SizedBox(height: 8),
              for (final t in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SgCardBox(
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(color: t.scanned ? SG.tealSoft : SG.surface, shape: BoxShape.circle),
                        child: Icon(t.scanned ? Icons.check_rounded : Icons.person_outline_rounded, color: t.scanned ? SG.tealDark : SG.muted),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t.name.isEmpty ? (t.customer ?? '—') : t.name, style: SG.body(15, weight: FontWeight.w700)),
                          Text([if (t.label.isNotEmpty) t.label, '#${t.code}', if (t.customer != null && t.customer != t.name) trf('حجز {0}', [t.customer!])].join(' · '),
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(12, color: SG.muted)),
                        ]),
                      ),
                      if (t.scanned)
                        SgTag(t.scannedAt == null ? tr('حضر') : '${t.scannedAt!.hour.toString().padLeft(2, '0')}:${t.scannedAt!.minute.toString().padLeft(2, '0')}',
                            bg: SG.tealSoft, fg: SG.tealDark)
                      else
                        SgTag(tr('لسه'), bg: SG.warningSoft, fg: SG.warning),
                    ]),
                  ),
                ),
            ]);
          },
        ),
      ]),
    );
  }
}
