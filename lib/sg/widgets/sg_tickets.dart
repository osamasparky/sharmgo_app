import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../data/sg_models.dart';
import '../i18n/sg_i18n.dart';
import '../theme/sg_theme.dart';
import 'sg_widgets.dart';

/// One QR per person, swipeable. The QR holds the signed scan link the
/// provider's scanner checks — each guest is checked in on their own ticket.
class SgTicketsPager extends StatefulWidget {
  final List<SgTicket> tickets;
  final bool showService;
  const SgTicketsPager(this.tickets, {super.key, this.showService = false});
  @override
  State<SgTicketsPager> createState() => _State();
}

class _State extends State<SgTicketsPager> {
  int page = 0;

  @override
  Widget build(BuildContext context) {
    final list = widget.tickets.where((t) => t.qrData != null).toList();
    if (list.isEmpty) return const SizedBox.shrink();
    return Column(children: [
      SizedBox(
        height: widget.showService ? 318 : 296,
        child: PageView.builder(
          itemCount: list.length,
          controller: PageController(viewportFraction: list.length > 1 ? .86 : 1),
          onPageChanged: (i) => setState(() => page = i),
          itemBuilder: (_, i) => Padding(
            padding: EdgeInsets.symmetric(horizontal: list.length > 1 ? 6 : 0),
            child: _TicketCard(list[i], i, list.length, widget.showService),
          ),
        ),
      ),
      if (list.length > 1) ...[
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < list.length; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == page ? 18 : 7,
              height: 7,
              decoration: BoxDecoration(color: i == page ? SG.purple : SG.line, borderRadius: BorderRadius.circular(9)),
            ),
        ]),
      ],
    ]);
  }
}

class _TicketCard extends StatelessWidget {
  final SgTicket t;
  final int index, count;
  final bool showService;
  const _TicketCard(this.t, this.index, this.count, this.showService);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: SG.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: t.scanned ? SG.teal : SG.line, width: t.scanned ? 2 : 1),
      ),
      child: Column(children: [
        if (showService)
          Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(13, weight: FontWeight.w800, color: SG.purple)),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.name.isEmpty ? trf('ضيف {0}', [index + 1]) : t.name,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(15, weight: FontWeight.w800)),
              Text([if (t.label.isNotEmpty) t.label, trf('تذكرة {0} من {1}', [index + 1, count])].join(' · '),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(12, color: SG.muted)),
            ]),
          ),
          if (t.scanned)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: SG.tealSoft, borderRadius: BorderRadius.circular(99)),
              child: SgCheckLine(tr('اتسجل الدخول'), size: 11, weight: FontWeight.w800, expand: false),
            ),
        ]),
        const SizedBox(height: 10),
        Expanded(
          child: Opacity(
            opacity: t.scanned ? .35 : 1,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: QrImageView(
                data: t.qrData!,
                eyeStyle: const QrEyeStyle(color: SG.navy, eyeShape: QrEyeShape.square),
                dataModuleStyle: const QrDataModuleStyle(color: SG.navy),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(t.scanned ? tr('التذكرة دي اتستخدمت') : tr('وريها عند الدخول — لكل فرد تذكرته'),
            style: SG.body(12, color: t.scanned ? SG.tealDark : SG.muted)),
      ]),
    );
  }
}
