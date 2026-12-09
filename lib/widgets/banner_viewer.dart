import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/supabase_config.dart';

/// Pantalla completa para ver los banners: zoom, me gusta y comentarios.
class BannerViewer extends StatefulWidget {
  final List<(String, String)> items; // (ruta, url)
  final int inicial;
  const BannerViewer({super.key, required this.items, this.inicial = 0});

  @override
  State<BannerViewer> createState() => _BannerViewerState();
}

class _BannerViewerState extends State<BannerViewer> {
  late final PageController _pc = PageController(initialPage: widget.inicial);
  late int _i = widget.inicial;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text('${_i + 1} / ${items.length}'),
      ),
      body: Column(children: [
        Expanded(
          child: PageView.builder(
            controller: _pc,
            itemCount: items.length,
            onPageChanged: (i) => setState(() => _i = i),
            itemBuilder: (_, i) =>
                _ZoomPage(ruta: items[i].$1, url: items[i].$2),
          ),
        ),
        SafeArea(
          top: false,
          child: _Acciones(key: ValueKey(items[_i].$1), ruta: items[_i].$1),
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ Zoom

class _ZoomPage extends StatefulWidget {
  final String ruta;
  final String url;
  const _ZoomPage({required this.ruta, required this.url});

  @override
  State<_ZoomPage> createState() => _ZoomPageState();
}

class _ZoomPageState extends State<_ZoomPage> {
  final _tc = TransformationController();
  bool _zoom = false;
  Offset _punto = Offset.zero;

  @override
  void initState() {
    super.initState();
    _tc.addListener(() {
      final z = _tc.value.getMaxScaleOnAxis() > 1.01;
      if (z != _zoom) setState(() => _zoom = z);
    });
  }

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  void _dobleToque() {
    if (_zoom) {
      _tc.value = Matrix4.identity();
    } else {
      _tc.value = Matrix4.diagonal3Values(2.5, 2.5, 1)
        ..setTranslationRaw(-_punto.dx * 1.5, -_punto.dy * 1.5, 0);
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onDoubleTapDown: (d) => _punto = d.localPosition,
        onDoubleTap: _dobleToque,
        child: InteractiveViewer(
          transformationController: _tc,
          minScale: 1,
          maxScale: 5,
          panEnabled: _zoom,
          child: CachedNetworkImage(
            imageUrl: widget.url,
            cacheKey: widget.ruta,
            width: double.infinity,
            height: double.infinity,
            fit: BoxFit.contain,
            placeholder: (_, __) =>
                const Center(child: CircularProgressIndicator()),
            errorWidget: (_, __, ___) => const Center(
                child: Icon(Icons.broken_image_rounded,
                    color: Colors.white54, size: 48)),
          ),
        ),
      );
}

// ------------------------------------------------- Me gusta y comentarios

Future<String> _idDelCelular() async {
  final usuario = db.auth.currentUser?.id;
  if (usuario != null) return usuario;
  final p = await SharedPreferences.getInstance();
  var id = p.getString('device_id');
  if (id == null) {
    id = '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32)}';
    await p.setString('device_id', id);
  }
  return id;
}

class _Acciones extends StatefulWidget {
  final String ruta;
  const _Acciones({super.key, required this.ruta});

  @override
  State<_Acciones> createState() => _AccionesState();
}

class _AccionesState extends State<_Acciones> {
  String? _id;
  int _likes = 0;
  bool _liked = false;
  int _nComentarios = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final id = await _idDelCelular();
      final l = await db
          .from('banner_likes')
          .select('device_id')
          .eq('banner', widget.ruta);
      final c = await db
          .from('banner_comments')
          .select('id')
          .eq('banner', widget.ruta);
      if (!mounted) return;
      setState(() {
        _id = id;
        _likes = l.length;
        _liked = l.any((r) => r['device_id'] == id);
        _nComentarios = c.length;
      });
    } catch (e) {
      debugPrint('Banner acciones: $e');
    }
  }

  Future<void> _like() async {
    final id = _id;
    if (id == null || _busy) return;
    _busy = true;
    final quita = _liked;
    setState(() {
      _liked = !quita;
      _likes += quita ? -1 : 1;
    });
    try {
      if (quita) {
        await db
            .from('banner_likes')
            .delete()
            .eq('banner', widget.ruta)
            .eq('device_id', id);
      } else {
        await db
            .from('banner_likes')
            .insert({'banner': widget.ruta, 'device_id': id});
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _liked = quita;
          _likes += quita ? 1 : -1;
        });
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No se pudo guardar tu me gusta.')));
      }
    }
    _busy = false;
  }

  void _comentar() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0E1A33),
      builder: (_) => _Comentarios(
        ruta: widget.ruta,
        alCambiar: (n) {
          if (mounted) setState(() => _nComentarios = n);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(children: [
          TextButton.icon(
            onPressed: _like,
            icon: Icon(
                _liked
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: _liked ? Colors.redAccent : Colors.white),
            label: Text('$_likes',
                style: const TextStyle(color: Colors.white, fontSize: 16)),
          ),
          const SizedBox(width: 8),
          TextButton.icon(
            onPressed: _comentar,
            icon: const Icon(Icons.chat_bubble_outline_rounded,
                color: Colors.white),
            label: Text('$_nComentarios',
                style: const TextStyle(color: Colors.white, fontSize: 16)),
          ),
          const Spacer(),
          const Text('Pellizca o toca dos veces para ampliar',
              style: TextStyle(color: Colors.white54, fontSize: 11)),
        ]),
      );
}

class _Comentarios extends StatefulWidget {
  final String ruta;
  final void Function(int) alCambiar;
  const _Comentarios({required this.ruta, required this.alCambiar});

  @override
  State<_Comentarios> createState() => _ComentariosState();
}

class _ComentariosState extends State<_Comentarios> {
  final _texto = TextEditingController();
  List<Map<String, dynamic>> _lista = [];
  bool _cargando = true;
  bool _enviando = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    try {
      final r = await db
          .from('banner_comments')
          .select()
          .eq('banner', widget.ruta)
          .order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _lista = r;
        _cargando = false;
      });
      widget.alCambiar(r.length);
    } catch (e) {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _enviar() async {
    final t = _texto.text.trim();
    if (t.isEmpty || _enviando) return;
    setState(() => _enviando = true);
    try {
      final correo = db.auth.currentUser?.email;
      final autor = correo != null ? correo.split('@').first : 'Anónimo';
      await db.from('banner_comments').insert(
          {'banner': widget.ruta, 'author': autor, 'body': t});
      _texto.clear();
      await _cargar();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No se pudo enviar el comentario.')));
      }
    }
    if (mounted) setState(() => _enviando = false);
  }

  String _fecha(dynamic iso) {
    final d = DateTime.tryParse('$iso')?.toLocal();
    if (d == null) return '';
    String t(int n) => n.toString().padLeft(2, '0');
    return '${t(d.day)}/${t(d.month)} ${t(d.hour)}:${t(d.minute)}';
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.6,
          child: Column(children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Comentarios',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
            Expanded(
              child: _cargando
                  ? const Center(child: CircularProgressIndicator())
                  : _lista.isEmpty
                      ? const Center(child: Text('Sé el primero en comentar.'))
                      : ListView.builder(
                          itemCount: _lista.length,
                          itemBuilder: (_, i) {
                            final c = _lista[i];
                            return ListTile(
                              title: Text('${c['author']}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              subtitle: Text('${c['body']}'),
                              trailing: Text(_fecha(c['created_at']),
                                  style: const TextStyle(
                                      fontSize: 11, color: Colors.white54)),
                            );
                          },
                        ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: _texto,
                    maxLength: 500,
                    maxLines: null,
                    decoration: const InputDecoration(
                        hintText: 'Escribe un comentario...',
                        counterText: ''),
                  ),
                ),
                IconButton(
                  onPressed: _enviando ? null : _enviar,
                  icon: const Icon(Icons.send_rounded),
                ),
              ]),
            ),
          ]),
        ),
      );
}
