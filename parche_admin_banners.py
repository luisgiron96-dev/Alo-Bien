from pathlib import Path

PANTALLA = r"""import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/supabase_config.dart';

class BannersScreen extends StatefulWidget {
  const BannersScreen({super.key});
  @override
  State<BannersScreen> createState() => _BannersState();
}

class _BannersState extends State<BannersScreen> {
  List<(String, String)> _items = []; // (ruta, url)
  bool _busy = true;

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
      final nuevos = <(String, String)>[];
      for (final f in await bucket.list(path: 'banners')) {
        if (f.name.startsWith('.')) continue;
        final ruta = 'banners/${f.name}';
        nuevos.add((ruta, await bucket.createSignedUrl(ruta, 3600)));
      }
      _items = nuevos;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('No se pudo: $e')));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _subir() async {
    final f = await FilePicker.pickFile(type: FileType.image);
    final ruta = f?.path;
    if (ruta == null || !mounted) return;
    final ext = ruta.split('.').last.toLowerCase();
    await _run(() => db.storage.from('covers').upload(
        'banners/${DateTime.now().millisecondsSinceEpoch}.$ext', File(ruta)));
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
          const Text('Imagen horizontal, ideal 1600 x 600.'),
          if (_busy) const LinearProgressIndicator(),
          for (final (ruta, url) in _items) ...[
            const SizedBox(height: 16),
            AspectRatio(
                aspectRatio: 16 / 6,
                child: Image.network(url, fit: BoxFit.cover)),
            TextButton.icon(
                onPressed: _busy
                    ? null
                    : () => _run(
                        () => db.storage.from('covers').remove([ruta])),
                icon: const Icon(Icons.delete_rounded),
                label: const Text('Eliminar')),
          ],
        ]),
      );
}
"""

ruta = Path("lib/features/creator/creator_dashboard_screen.dart")
t = ruta.read_text(encoding="utf-8")
if "BannersScreen" in t:
    raise SystemExit("Ya estaba aplicado.")
CAMBIOS = [
 ("import 'upload_content_screen.dart';\n",
  "import 'upload_content_screen.dart';\nimport 'banners_screen.dart';\n"),
 ("              const SizedBox(height: 14),\n              Row(children: [\n",
  """              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const BannersScreen())),
                icon: const Icon(Icons.view_carousel_rounded),
                label: const Text('Administrar banners'),
              ),
              const SizedBox(height: 14),
              Row(children: [
"""),
]
for viejo, nuevo in CAMBIOS:
    if t.count(viejo) != 1:
        raise SystemExit("No aplicado. No encontre: " + viejo)
    t = t.replace(viejo, nuevo)
Path("lib/features/creator/banners_screen.dart").write_text(PANTALLA, encoding="utf-8")
ruta.write_text(t, encoding="utf-8")
print("OK banners")
