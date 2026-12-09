from pathlib import Path

if not Path("assets/images/banner_alobien.jpg").exists():
    raise SystemExit("Primero copia la imagen a assets/images/banner_alobien.jpg")

CARRUSEL = r"""import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/supabase_config.dart';

/// Cambia cada vez que se publica un banner (aqui o en otro celular).
final bannerVersion = ValueNotifier<int>(0);
final bannerChannel = db.channel('banners')
  ..onBroadcast(event: 'nuevo', callback: (_) => bannerVersion.value++)
  ..subscribe();

const _fijo = Image(
    image: AssetImage('assets/images/banner_alobien.jpg'), fit: BoxFit.cover);

class BannerCarousel extends StatefulWidget {
  const BannerCarousel({super.key});
  @override
  State<BannerCarousel> createState() => _BannerState();
}

class _BannerState extends State<BannerCarousel> {
  List<(String, String)> _items = []; // (ruta, url)

  @override
  void initState() {
    super.initState();
    bannerChannel; // abre el canal en tiempo real
    bannerVersion.addListener(_nuevo);
    _load();
  }

  @override
  void dispose() {
    bannerVersion.removeListener(_nuevo);
    super.dispose();
  }

  void _nuevo() {
    _load();
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ALO BIEN publicó un nuevo banner')));
  }

  Future<void> _load() async {
    try {
      final bucket = db.storage.from('covers');
      final names = [
        for (final f in await bucket.list(path: 'banners'))
          if (!f.name.startsWith('.')) f.name
      ]..sort((a, b) => b.compareTo(a));
      final items = <(String, String)>[];
      for (final n in names) {
        final p = 'banners/$n';
        items.add((p, await bucket.createSignedUrl(p, 3600)));
      }
      if (mounted) setState(() => _items = items);
    } catch (e) {
      debugPrint('Banners: $e');
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: AspectRatio(
          aspectRatio: 1600 / 664,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: _items.isEmpty
                ? _fijo
                : PageView(children: [
                    for (final (ruta, url) in _items)
                      CachedNetworkImage(
                        imageUrl: url,
                        cacheKey: ruta, // se descarga una sola vez
                        fit: BoxFit.cover,
                        placeholder: (_, __) => _fijo,
                        errorWidget: (_, __, ___) => _fijo,
                      ),
                  ]),
          ),
        ),
      );
}
"""

H = "lib/features/home/home_screen.dart"
B = "lib/features/creator/banners_screen.dart"
CAMBIOS = {
 H: [
  ("            const BannerCarousel(fallback: _BrandBanner()),\n",
   "            const BannerCarousel(),\n"),
  ("            const SizedBox(height: 24),\n          ],\n        );\n",
   "            const SizedBox(height: 8),\n            const _BrandBanner(),\n            const SizedBox(height: 24),\n          ],\n        );\n"),
 ],
 B: [
  ("import '../../core/supabase_config.dart';\n",
   "import '../../core/supabase_config.dart';\nimport '../../widgets/banner_carousel.dart';\n"),
  ("""    final ext = ruta.split('.').last.toLowerCase();
    await _run(() => db.storage.from('covers').upload(
        'banners/${DateTime.now().millisecondsSinceEpoch}.$ext', File(ruta)));
""", """    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Vista previa'),
        content: SizedBox(
          width: double.maxFinite,
          child: AspectRatio(
              aspectRatio: 1600 / 664,
              child: Image.file(File(ruta), fit: BoxFit.cover)),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Publicar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final ext = ruta.split('.').last.toLowerCase();
    await _run(() async {
      await db.storage.from('covers').upload(
          'banners/${DateTime.now().millisecondsSinceEpoch}.$ext', File(ruta));
      await bannerChannel.sendBroadcastMessage(event: 'nuevo', payload: {});
      bannerVersion.value++;
    });
"""),
  ("aspectRatio: 16 / 6,\n                child: Image.network",
   "aspectRatio: 1600 / 664,\n                child: Image.network"),
  ("ideal 1600 x 600.", "ideal 1600 x 664."),
 ],
}
nuevos = {}
for ruta, pares in CAMBIOS.items():
    t = Path(ruta).read_text(encoding="utf-8")
    for viejo, nuevo in pares:
        if t.count(viejo) != 1:
            raise SystemExit("No aplicado en " + ruta + ": " + viejo)
        t = t.replace(viejo, nuevo)
    nuevos[ruta] = t
nuevos["lib/widgets/banner_carousel.dart"] = CARRUSEL
for ruta, t in nuevos.items():
    Path(ruta).write_text(t, encoding="utf-8")
    print("OK", ruta)
