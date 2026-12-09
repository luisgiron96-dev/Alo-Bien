import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase_config.dart';
import '../../models/content_item.dart';
import '../../widgets/banner_carousel.dart';
import '../../widgets/banner_viewer.dart';
import 'upload_content_screen.dart' show makePushImage;

class BannersScreen extends StatefulWidget {
  const BannersScreen({super.key});
  @override
  State<BannersScreen> createState() => _BannersState();
}

class _BannersState extends State<BannersScreen> {
  static const _mime = <String, String>{
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
  };

  List<(String, String)> _items = []; // (ruta, url)
  bool _busy = true;
  bool _avisarUsuarios = true;

  @override
  void initState() {
    super.initState();
    _run(() async {});
  }

  Future<void> _run(Future<void> Function() accion) async {
    setState(() => _busy = true);
    try {
      await accion();
      final bucket = db.storage.from('covers');
      final names = [
        for (final f in await bucket.list(path: 'banners'))
          if (!f.name.startsWith('.')) f.name
      ]..sort((a, b) => b.compareTo(a));
      final rutas = [for (final n in names) 'banners/$n'];
      final urls = await Future.wait(
          [for (final r in rutas) bucket.createSignedUrl(r, 3600)]);
      _items = [for (var i = 0; i < rutas.length; i++) (rutas[i], urls[i])];
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('No se pudo: $e')));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  /// Sube el banner como una imagen de contenido: asi el servidor envia la
  /// notificacion push y la guarda en Novedades, igual que con cualquier
  /// contenido nuevo.
  Future<void> _avisar(String ruta, int ts, String ext) async {
    try {
      final tipo = _mime[ext] ?? 'image/jpeg';
      final mediaPath = 'image/${ts}_banner.$ext';
      final coverPath = '${ts}_banner.$ext';
      final opciones = FileOptions(contentType: tipo, upsert: false);

      await db.storage
          .from('media')
          .upload(mediaPath, File(ruta), fileOptions: opciones);
      await db.storage
          .from('covers')
          .upload(coverPath, File(ruta), fileOptions: opciones);

      // Imagen 1024x512 para la notificacion (si falla, se publica igual).
      try {
        final push = await compute(makePushImage, ruta);
        if (push != null) {
          await db.storage.from('covers').uploadBinary(
                'push/$coverPath.jpg',
                push,
                fileOptions:
                    const FileOptions(contentType: 'image/jpeg', upsert: false),
              );
        }
      } catch (_) {}

      await db.from('content').insert({
        'type': ContentType.image.name,
        'section': ContentSection.imagen.db,
        'price': null,
        'title': 'Nuevo banner de ALO BIEN',
        'description': null,
        'category': 'Banners',
        'artist': null,
        'file_path': mediaPath,
        'cover_path': coverPath,
        'featured': false,
        'status': 'published',
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                'El banner se publicó, pero no se pudo enviar la notificación: $e')));
      }
    }
  }

  Future<void> _subir() async {
    final f = await FilePicker.pickFile(type: FileType.image);
    final ruta = f?.path;
    if (ruta == null || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Vista previa'),
        content: StatefulBuilder(
          builder: (ctx, set) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(ctx).size.height * 0.45),
                child: SizedBox(
                  width: double.maxFinite,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(File(ruta), fit: BoxFit.contain),
                  ),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Avisar a los usuarios'),
                subtitle: const Text('Les llega una notificación.'),
                value: _avisarUsuarios,
                onChanged: (v) => set(() => _avisarUsuarios = v),
              ),
            ],
          ),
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
    final ts = DateTime.now().millisecondsSinceEpoch;
    await _run(() async {
      await db.storage
          .from('covers')
          .upload('banners/$ts.$ext', File(ruta));
      if (_avisarUsuarios) await _avisar(ruta, ts, ext);
      await bannerChannel.sendBroadcastMessage(event: 'nuevo', payload: {});
      bannerVersion.value++;
    });
  }

  Future<void> _eliminar(String ruta) async {
    final seguro = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar banner'),
        content: const Text('Se quitará de la pantalla de inicio.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Eliminar')),
        ],
      ),
    );
    if (seguro != true || !mounted) return;
    await _run(() => db.storage.from('covers').remove([ruta]));
    bannerCambio.value++;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Banners')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          FilledButton.icon(
              onPressed: _busy ? null : _subir,
              icon: const Icon(Icons.add_photo_alternate_rounded),
              label: const Text('Subir banner')),
          const SizedBox(height: 8),
          const Text(
              'Cualquier imagen horizontal. Se mostrará completa, sin recortes.'),
          if (_busy) const LinearProgressIndicator(),
          for (var i = 0; i < _items.length; i++) ...[
            const SizedBox(height: 16),
            GestureDetector(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => BannerViewer(items: _items, inicial: i))),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: CachedNetworkImage(
                  imageUrl: _items[i].$2,
                  cacheKey: _items[i].$1,
                  width: double.infinity,
                  fit: BoxFit.fitWidth,
                  placeholder: (_, __) => const SizedBox(
                      height: 160,
                      child: Center(child: CircularProgressIndicator())),
                  errorWidget: (_, __, ___) => const SizedBox(
                      height: 160,
                      child: Center(
                          child: Icon(Icons.broken_image_rounded, size: 40))),
                ),
              ),
            ),
            TextButton.icon(
                onPressed: _busy ? null : () => _eliminar(_items[i].$1),
                icon: const Icon(Icons.delete_rounded),
                label: const Text('Eliminar')),
          ],
        ]),
      );
}
