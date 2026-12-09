from pathlib import Path

BANNER = r"""import 'package:flutter/material.dart';

import '../core/supabase_config.dart';

/// Imágenes horizontales de Storage: covers/banners. Si no hay, muestra el fijo.
class BannerCarousel extends StatefulWidget {
  final Widget fallback;
  const BannerCarousel({super.key, required this.fallback});
  @override
  State<BannerCarousel> createState() => _BannerState();
}

class _BannerState extends State<BannerCarousel> {
  late final Future<List<String>> _urls = _load();

  Future<List<String>> _load() async {
    final bucket = db.storage.from('covers');
    final files = await bucket.list(path: 'banners');
    final paths = [
      for (final f in files)
        if (!f.name.startsWith('.')) 'banners/${f.name}'
    ];
    if (paths.isEmpty) return [];
    final signed = await bucket.createSignedUrls(paths, 3600);
    return [for (final s in signed) s.signedUrl];
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<String>>(
        future: _urls,
        builder: (context, snap) {
          final urls = snap.data ?? const <String>[];
          if (urls.isEmpty) return widget.fallback;
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: AspectRatio(
              aspectRatio: 16 / 6,
              child: PageView(children: [
                for (final u in urls)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.network(u, fit: BoxFit.cover),
                  ),
              ]),
            ),
          );
        },
      );
}
"""

H = "lib/features/home/home_screen.dart"
S = "lib/features/splash/animated_splash.dart"
IMG = """Image.asset(
                          'assets/images/logo.png',
                          width: logoW,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                        ),"""
BLUR = """TweenAnimationBuilder<double>(
                          tween: Tween(begin: 14, end: 0),
                          duration: const Duration(milliseconds: 1100),
                          curve: Curves.easeOut,
                          builder: (_, s, child) => ImageFiltered(
                              imageFilter: ImageFilter.blur(sigmaX: s, sigmaY: s),
                              child: child),
                          child: """ + IMG + """
                        ),"""
CAMBIOS = {
 H: [
  ("import '../../widgets/alo_logo.dart';\n",
   "import '../../widgets/alo_logo.dart';\nimport '../../widgets/banner_carousel.dart';\n"),
  ("            const _BrandBanner(),\n",
   "            const BannerCarousel(fallback: _BrandBanner()),\n"),
 ],
 S: [
  ("import 'dart:math' as math;\n",
   "import 'dart:math' as math;\nimport 'dart:ui' show ImageFilter;\n"),
  (IMG, BLUR),
 ],
}
nuevos = {}
for ruta, pares in CAMBIOS.items():
    texto = Path(ruta).read_text(encoding="utf-8")
    for viejo, nuevo in pares:
        if texto.count(viejo) != 1:
            raise SystemExit("No aplicado en " + ruta)
        texto = texto.replace(viejo, nuevo)
    nuevos[ruta] = texto
nuevos["lib/widgets/banner_carousel.dart"] = BANNER
for ruta, texto in nuevos.items():
    Path(ruta).write_text(texto, encoding="utf-8")
    print("OK", ruta)
