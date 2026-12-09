import '../data/sg_prefs.dart' show SgFmt;
import 'sg_en.dart';

/// UI strings are written in Arabic (the design's source language) and looked up
/// in [sgEn] when the app runs in English. Unknown strings fall back to Arabic.
String tr(String ar) => SgFmt.lang == 'ar' ? ar : (sgEn[ar] ?? ar);

/// [tr] with positional placeholders: `trf('{0} تجربة', [n])`.
String trf(String ar, List<Object?> args) {
  var s = tr(ar);
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', '${args[i] ?? ''}');
  }
  return s;
}

bool get sgIsAr => SgFmt.lang == 'ar';

/// "from → to" arrow in reading direction.
String get sgArrow => sgIsAr ? '←' : '→';
