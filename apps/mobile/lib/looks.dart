/// Made by tools/build_skins.py: do not edit by hand. The looks a person or a school can choose, the same as on the website.
library;

import 'package:material_ui/material_ui.dart' show Color;

/// The colours of a look by day or by night.
class Tone {
  const Tone({required this.page, required this.ink, required this.quiet, required this.soft, required this.card, required this.line, required this.brand, required this.brandInk, required this.accent});
  final Color page, ink, quiet, soft, card, line, brand, brandInk, accent;
}

class Look {
  const Look(this.id, this.name, this.line, {required this.day, required this.night, required this.spark, required this.onSpark, required this.warn});
  final String id, name, line;
  final Tone day, night;
  final Color spark, onSpark, warn;
}

/// The first one is the look of Supademy itself.
const looks = <Look>[
  Look('askolar', 'Supademy', 'The navy of the logo for words and buttons, on white with a pale blue tint.',
      day: Tone(page: Color(0xFFF0F3F9), ink: Color(0xFF101A3A), quiet: Color(0xFF4C5674), soft: Color(0xFFE8EDF6), card: Color(0xFFFFFFFF), line: Color(0xFFADB6C9), brand: Color(0xFF1B2C66), brandInk: Color(0xFF131F4B), accent: Color(0xFF1B2C66)),
      night: Tone(page: Color(0xFF090E20), ink: Color(0xFFE9ECF8), quiet: Color(0xFFA9B2D0), soft: Color(0xFF111931), card: Color(0xFF18203E), line: Color(0xFF475175), brand: Color(0xFFAEBCF5), brandInk: Color(0xFFCBD4FA), accent: Color(0xFFAEBCF5)),
      spark: Color(0xFFE3BD6A), onSpark: Color(0xFF101A3A), warn: Color(0xFFB5443B)),
  Look('deepsea', 'Deep sea', 'Navy words, deep teal for what you press, on white with a breath of sea water.',
      day: Tone(page: Color(0xFFEDF4F5), ink: Color(0xFF0C2233), quiet: Color(0xFF485F6B), soft: Color(0xFFE3EEF0), card: Color(0xFFFFFFFF), line: Color(0xFFA6BAC1), brand: Color(0xFF0B4F5E), brandInk: Color(0xFF083C48), accent: Color(0xFF0B4F5E)),
      night: Tone(page: Color(0xFF071419), ink: Color(0xFFE6F1F3), quiet: Color(0xFFA3BAC1), soft: Color(0xFF0D1F26), card: Color(0xFF11272F), line: Color(0xFF3E5860), brand: Color(0xFF7FD0DA), brandInk: Color(0xFFAEE4EA), accent: Color(0xFF7FD0DA)),
      spark: Color(0xFFE7B95C), onSpark: Color(0xFF0C2233), warn: Color(0xFFB5443B)),
  Look('glacier', 'Glacier', 'Slate blue and ice. Clear and quiet, like a page of a good atlas.',
      day: Tone(page: Color(0xFFEEF3F7), ink: Color(0xFF182838), quiet: Color(0xFF4C5F71), soft: Color(0xFFE4ECF3), card: Color(0xFFFFFFFF), line: Color(0xFFAAB8C6), brand: Color(0xFF2A5278), brandInk: Color(0xFF1F3F5E), accent: Color(0xFF2A5278)),
      night: Tone(page: Color(0xFF0B1219), ink: Color(0xFFE7EEF5), quiet: Color(0xFFA7B7C6), soft: Color(0xFF131D27), card: Color(0xFF182531), line: Color(0xFF435568), brand: Color(0xFFA3C9EC), brandInk: Color(0xFFC6DEF4), accent: Color(0xFFA3C9EC)),
      spark: Color(0xFFE5C07A), onSpark: Color(0xFF182838), warn: Color(0xFFB04642)),
  Look('evening', 'Evening', 'Indigo with a soft violet, the sky just after sunset.',
      day: Tone(page: Color(0xFFF2F2FA), ink: Color(0xFF1D1B3A), quiet: Color(0xFF575475), soft: Color(0xFFE8E8F5), card: Color(0xFFFFFFFF), line: Color(0xFFB5B4CD), brand: Color(0xFF383092), brandInk: Color(0xFF2B2474), accent: Color(0xFF383092)),
      night: Tone(page: Color(0xFF0E0D1E), ink: Color(0xFFEBEAF8), quiet: Color(0xFFB0ADD0), soft: Color(0xFF19182F), card: Color(0xFF211F3C), line: Color(0xFF524F71), brand: Color(0xFFB9B4FB), brandInk: Color(0xFFD3D0FD), accent: Color(0xFFB9B4FB)),
      spark: Color(0xFFE9BD7C), onSpark: Color(0xFF1D1B3A), warn: Color(0xFFB23F48)),
  Look('classroom', 'Classroom green', 'Deep green, gold and clay red on warm paper. A friendly serif for headings.',
      day: Tone(page: Color(0xFFF4F3EE), ink: Color(0xFF15231C), quiet: Color(0xFF55645B), soft: Color(0xFFEEEDE6), card: Color(0xFFFFFFFF), line: Color(0xFFB5B7AF), brand: Color(0xFF0F5A3D), brandInk: Color(0xFF0F5A3D), accent: Color(0xFF0F5A3D)),
      night: Tone(page: Color(0xFF0C1310), ink: Color(0xFFE8EEE9), quiet: Color(0xFFA2B1A8), soft: Color(0xFF141E19), card: Color(0xFF1A261F), line: Color(0xFF49564D), brand: Color(0xFF62C79A), brandInk: Color(0xFF93DEBA), accent: Color(0xFF6FCB9E)),
      spark: Color(0xFFE5A62B), onSpark: Color(0xFF1D2A22), warn: Color(0xFFB8432E)),
  Look('lake', 'Lake Tana', 'Calm teal and sand with a coral spark. Clean and scientific, no serif.',
      day: Tone(page: Color(0xFFECF4F3), ink: Color(0xFF14302F), quiet: Color(0xFF516967), soft: Color(0xFFE4EFED), card: Color(0xFFFFFFFF), line: Color(0xFFA7BBB8), brand: Color(0xFF0B6E75), brandInk: Color(0xFF0B6E75), accent: Color(0xFF0E7C86)),
      night: Tone(page: Color(0xFF0A1517), ink: Color(0xFFE4F0EE), quiet: Color(0xFF9BB3B0), soft: Color(0xFF112023), card: Color(0xFF14282C), line: Color(0xFF43595C), brand: Color(0xFF4FC3CB), brandInk: Color(0xFF8ADDE2), accent: Color(0xFF5FD0D6)),
      spark: Color(0xFFE8B04A), onSpark: Color(0xFF14302F), warn: Color(0xFFD9593D)),
  Look('sunrise', 'Sunrise', 'Bright orange, magenta and plum. Bold and playful, for younger learners.',
      day: Tone(page: Color(0xFFFBF1E9), ink: Color(0xFF2B1A1F), quiet: Color(0xFF6E5A5F), soft: Color(0xFFF9EADF), card: Color(0xFFFFFFFF), line: Color(0xFFC7B3A8), brand: Color(0xFFC2410C), brandInk: Color(0xFFB3380A), accent: Color(0xFFBE185D)),
      night: Tone(page: Color(0xFF1A1113), ink: Color(0xFFF6E9EA), quiet: Color(0xFFC0A9AE), soft: Color(0xFF261A1D), card: Color(0xFF312025), line: Color(0xFF624F54), brand: Color(0xFFFB923C), brandInk: Color(0xFFFDBA74), accent: Color(0xFFF472B6)),
      spark: Color(0xFFFBBF24), onSpark: Color(0xFF2B1A1F), warn: Color(0xFFE11D48)),
  Look('coffee', 'Buna', 'Roasted coffee, cream and a green leaf. Warm and quiet, good for long reading.',
      day: Tone(page: Color(0xFFF8F2EB), ink: Color(0xFF2A1C13), quiet: Color(0xFF665448), soft: Color(0xFFF3EBE0), card: Color(0xFFFFFFFF), line: Color(0xFFC2B5A6), brand: Color(0xFF7A4523), brandInk: Color(0xFF66381B), accent: Color(0xFF7A4523)),
      night: Tone(page: Color(0xFF15100C), ink: Color(0xFFF1E8DE), quiet: Color(0xFFB7A596), soft: Color(0xFF211A14), card: Color(0xFF2B211A), line: Color(0xFF5D5147), brand: Color(0xFFDBA679), brandInk: Color(0xFFECC3A0), accent: Color(0xFFDBA679)),
      spark: Color(0xFFD9A441), onSpark: Color(0xFF2A1C13), warn: Color(0xFFB23A2A)),
  Look('meskel', 'Meskel', 'The yellow daisy of September on fresh green. Bright and cheerful.',
      day: Tone(page: Color(0xFFF4F4E4), ink: Color(0xFF1C2614), quiet: Color(0xFF58634B), soft: Color(0xFFEFEED7), card: Color(0xFFFFFFFF), line: Color(0xFFB7B99F), brand: Color(0xFF2F6B1F), brandInk: Color(0xFF265819), accent: Color(0xFF2F6B1F)),
      night: Tone(page: Color(0xFF10140B), ink: Color(0xFFEDF2E2), quiet: Color(0xFFA9B596), soft: Color(0xFF191F12), card: Color(0xFF1F2716), line: Color(0xFF4D5640), brand: Color(0xFFA8D672), brandInk: Color(0xFFC3E598), accent: Color(0xFFA8D672)),
      spark: Color(0xFFF6C915), onSpark: Color(0xFF1C2614), warn: Color(0xFFC0451D)),
  Look('violet', 'Night sky', 'Deep violet with a little pink. Calm by day, striking in the dark.',
      day: Tone(page: Color(0xFFF4F1FB), ink: Color(0xFF1F1A38), quiet: Color(0xFF5C5678), soft: Color(0xFFEFEBFA), card: Color(0xFFFFFFFF), line: Color(0xFFB9B4CC), brand: Color(0xFF5B3FC4), brandInk: Color(0xFF4A31A8), accent: Color(0xFF5B3FC4)),
      night: Tone(page: Color(0xFF100D1C), ink: Color(0xFFEBE8F8), quiet: Color(0xFFAAA3C8), soft: Color(0xFF1C172D), card: Color(0xFF241E37), line: Color(0xFF544D69), brand: Color(0xFFB9A6FF), brandInk: Color(0xFFCFC2FF), accent: Color(0xFFB9A6FF)),
      spark: Color(0xFFFF9EC4), onSpark: Color(0xFF33122A), warn: Color(0xFFC5304F)),
  Look('contrast', 'High contrast', 'Black on white, with strong lines. The easiest to see in sunlight or with weak eyes.',
      day: Tone(page: Color(0xFFFFFFFF), ink: Color(0xFF000000), quiet: Color(0xFF2B2B2B), soft: Color(0xFFF2F2F2), card: Color(0xFFFFFFFF), line: Color(0xFF6B6B6B), brand: Color(0xFF00309C), brandInk: Color(0xFF00236F), accent: Color(0xFF00309C)),
      night: Tone(page: Color(0xFF000000), ink: Color(0xFFFFFFFF), quiet: Color(0xFFE2E2E2), soft: Color(0xFF121212), card: Color(0xFF0A0A0A), line: Color(0xFF9A9A9A), brand: Color(0xFFFFE04A), brandInk: Color(0xFFFFEA85), accent: Color(0xFFFFE04A)),
      spark: Color(0xFFFFD400), onSpark: Color(0xFF000000), warn: Color(0xFFA80000)),
];

/// Colours by language (the admin turns each on or off): the band, the accent by day and by night.
const tongues = <String, (List<Color>, Color, Color)>{
  'am': ([Color(0xFF2F8A57), Color(0xFFEDC23C), Color(0xFFCC4236)], Color(0xFF18713F), Color(0xFF74D3A0)),
  'om': ([Color(0xFF17171B), Color(0xFFC8242F), Color(0xFFFFFFFF)], Color(0xFFB3262E), Color(0xFFFF9D96)),
  'sw': ([Color(0xFFC8242F), Color(0xFF17171B), Color(0xFF1D8A4A), Color(0xFFE9B530), Color(0xFF1D8A4A), Color(0xFF17171B)], Color(0xFF94560A), Color(0xFFF0BA55)),
};
