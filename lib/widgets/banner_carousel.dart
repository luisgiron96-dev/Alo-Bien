import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/supabase_config.dart';
import 'banner_viewer.dart';

/// Cambia cada vez que se publica un banner (aqui o en otro celular).
final bannerVersion = ValueNotifier<int>(0);

/// Cambia cuando solo hay que recargar (por ejemplo, al eliminar un banner).
final bannerCambio = ValueNotifier<int>(0);

final bannerChannel = db.channel('banners')
  ..onBroadcast(event: 'nuevo', callback: (_) => bannerVersion.value++)
  ..subscribe();

/// Banner de marca: solo se muestra mientras no haya banners publicados.
const _fijo = Image(
    image: AssetImage('assets/images/banner_alobien.jpg'), fit: BoxFit.cover);
const _aspectoFijo = 1600 / 664;

class BannerCarousel extends StatefulWidget {
  const BannerCarousel({super.key});
  @override
  State<BannerCarousel> createState() => _BannerState();
}

class _BannerState extends State<BannerCarousel> {
  List<(String, String)> _items = []; // (ruta, url)
  final Map<String, double> _aspecto = {}; // ruta -> ancho / alto real
  final _pc = PageController();
  int _index = 0;

  @override
  void initState() {
    super.initState();
    bannerChannel; // abre el canal en tiempo real
    bannerVersion.addListener(_nuevo);
    bannerCambio.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    bannerVersion.removeListener(_nuevo);
    bannerCambio.removeListener(_load);
    _pc.dispose();
    super.dispose();
  }

  void _nuevo() {
    _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
          const SnackBar(content: Text('ALO BIEN publicó un nuevo banner')));
  }

  Future<void> _load() async {
    try {
      final bucket = db.storage.from('covers');
      final names = [
        for (final f in await bucket.list(path: 'banners'))
          if (!f.name.startsWith('.')) f.name
      ]..sort((a, b) => b.compareTo(a));
      final rutas = [for (final n in names) 'banners/$n'];
      // Todas las URLs a la vez (mucho mas rapido que una por una).
      final urls = await Future.wait(
          [for (final r in rutas) bucket.createSignedUrl(r, 3600)]);
      final items = <(String, String)>[
        for (var i = 0; i < rutas.length; i++) (rutas[i], urls[i])
      ];
      if (!mounted) return;
      setState(() {
        _items = items;
        if (_index >= items.length) {
          _index = 0;
          if (_pc.hasClients) _pc.jumpToPage(0);
        }
      });
      for (final (r, u) in items) {
        _medir(r, u);
      }
    } catch (e) {
      debugPrint('Banners: $e');
    }
  }

  /// Lee el tamano real de la imagen para ajustar el alto del banner.
  void _medir(String ruta, String url) {
    if (_aspecto.containsKey(ruta)) return;
    final stream = CachedNetworkImageProvider(url, cacheKey: ruta)
        .resolve(const ImageConfiguration());
    late ImageStreamListener oyente;
    oyente = ImageStreamListener((info, _) {
      stream.removeListener(oyente);
      if (!mounted) return;
      setState(
          () => _aspecto[ruta] = info.image.width / info.image.height);
    }, onError: (_, __) => stream.removeListener(oyente));
    stream.addListener(oyente);
  }

  double get _aspectoActual {
    if (_items.isEmpty) return _aspectoFijo;
    final ruta = _items[_index.clamp(0, _items.length - 1)].$1;
    return (_aspecto[ruta] ?? _aspectoFijo).clamp(1.0, 2.6).toDouble();
  }

  void _abrir(int i) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => BannerViewer(items: _items, inicial: i)));
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Column(children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
            child: AspectRatio(
              aspectRatio: _aspectoActual,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: ColoredBox(
                  color: const Color(0xFF071226),
                  child: _items.isEmpty
                      ? _fijo
                      : Stack(fit: StackFit.expand, children: [
                          PageView.builder(
                            controller: _pc,
                            allowImplicitScrolling: true, // precarga vecinos
                            itemCount: _items.length,
                            onPageChanged: (i) => setState(() => _index = i),
                            itemBuilder: (_, i) => GestureDetector(
                              onTap: () => _abrir(i),
                              child: CachedNetworkImage(
                                imageUrl: _items[i].$2,
                                cacheKey: _items[i].$1, // se baja una sola vez
                                width: double.infinity,
                                height: double.infinity,
                                fit: BoxFit.contain,
                                fadeInDuration:
                                    const Duration(milliseconds: 150),
                                placeholder: (_, __) => const Center(
                                    child: SizedBox(
                                        width: 28,
                                        height: 28,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2))),
                                errorWidget: (_, __, ___) => const Center(
                                    child: Icon(Icons.broken_image_rounded,
                                        color: Colors.white54, size: 40)),
                              ),
                            ),
                          ),
                          const Positioned(
                            right: 8,
                            bottom: 8,
                            child: IgnorePointer(
                              child: CircleAvatar(
                                radius: 14,
                                backgroundColor: Color(0x99000000),
                                child: Icon(Icons.zoom_out_map_rounded,
                                    size: 16, color: Colors.white),
                              ),
                            ),
                          ),
                        ]),
                ),
              ),
            ),
          ),
          if (_items.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < _items.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _index ? 16 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == _index ? Colors.white : Colors.white24,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
              ]),
            ),
        ]),
      );
}
