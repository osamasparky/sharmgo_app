import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/sg_api.dart';
import '../../data/sg_models.dart';
import '../../theme/sg_theme.dart';
import '../../widgets/sg_cards.dart';
import '../../widgets/sg_widgets.dart';
import '../../i18n/sg_i18n.dart';

/// Favorites content — shown as the "المفضلة" tab inside My trips.
class SgFavoritesBody extends ConsumerStatefulWidget {
  const SgFavoritesBody({super.key});
  @override
  ConsumerState<SgFavoritesBody> createState() => _State();
}

class _State extends ConsumerState<SgFavoritesBody> {
  String filter = '';

  static const groups = {
    'tour': ['tour', 'boat'],
    'stay': ['hotel', 'space'],
    'event': ['event', 'museum'],
    'product': ['product'],
  };

  @override
  Widget build(BuildContext context) {
    final authed = ref.watch(sgIsAuthed);
    final res = ref.watch(sgWishlistProvider);
    final all = res.value ?? const <SgItem>[];
    final items = filter.isEmpty ? all : all.where((e) => groups[filter]!.contains(e.type)).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final f in [('', trf('الكل · {0}', [all.length])), ('tour', tr('رحلات')), ('stay', tr('إقامة')), ('event', tr('فعاليات')), ('product', tr('هدايا'))])
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: SgChip(f.$2, height: 34, softActive: true, active: filter == f.$1, onTap: () => setState(() => filter = f.$1)),
              ),
          ]),
        ),
        const SizedBox(height: 18),
        if (!authed)
          SgEmpty(
            icon: Icons.favorite_border_rounded,
            title: tr('احفظ اللي عاجبك'),
            message: tr('سجّل دخولك واضغط على القلب في أي رحلة أو فندق.'),
            action: tr('دخول'),
            onAction: () => context.push('/login?redirect=/reservations?tab=fav'),
          )
        else if (res.isLoading && all.isEmpty)
          const SgLoading()
        else if (res.hasError)
          SgError(error: res.error, onRetry: () => ref.invalidate(sgWishlistProvider))
        else if (items.isEmpty)
          SgEmpty(
            icon: Icons.favorite_border_rounded,
            title: tr('مفيش حاجة هنا لسه'),
            message: tr('اضغط على ♡ في أي تجربة عشان تلاقيها هنا.'),
            action: tr('استكشف'),
            onAction: () => context.go('/home'),
          )
        else
          GridView.builder(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 18, mainAxisExtent: 250),
            itemBuilder: (_, i) {
              final it = items[i];
              return GestureDetector(
                onTap: () => sgOpenItem(context, it),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SgImage(
                    url: it.image,
                    mood: SgMoodGradient.forType(it.type, i),
                    height: 170,
                    borderRadius: i.isEven ? SG.signature(24, 60) : BorderRadius.circular(24),
                    child: Stack(children: [
                      PositionedDirectional(top: 10, start: 10, child: SgPill(sgTypeSingular[it.type] ?? '')),
                      PositionedDirectional(top: 8, end: 8, child: SgWishButton(item: it, size: 36)),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  Text(it.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: SG.body(14, weight: FontWeight.w700, height: 1.3)),
                  Text.rich(TextSpan(style: SG.body(12, color: SG.muted), children: [
                    TextSpan(text: tr('من ')),
                    TextSpan(text: sgMoney(it.finalPrice), style: SG.display(14)),
                    TextSpan(text: ' ${sgUnit(it.type)}'),
                  ])),
                ]),
              );
            },
          ),
      ]);
  }
}
