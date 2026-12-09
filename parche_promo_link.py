from pathlib import Path

CAMBIOS = {
 "lib/models/content_item.dart": [
  ("video('videos', 'Videos',", "video('videos', 'Promo Video',"),
  ("  bool get isNew =>",
   """  /// El video es un enlace externo (no un archivo guardado en Supabase).
  bool get isLink => filePath?.startsWith('https://') ?? false;

  bool get isNew =>"""),
 ],
 "lib/features/creator/upload_content_screen.dart": [
  ("  final _price = TextEditingController();\n",
   "  final _price = TextEditingController();\n  final _link = TextEditingController();\n"),
  ("    _price.dispose();\n", "    _price.dispose();\n    _link.dispose();\n"),
  ("""    if (_file == null || _file!.path == null) {
      setState(() => _error = 'Elige el archivo principal.');
      return;
    }
""", """    final link = _type == ContentType.video ? _link.text.trim() : '';
    if (link.isNotEmpty) {
      final u = Uri.tryParse(link);
      if (u == null || u.scheme != 'https' || u.host.isEmpty) {
        setState(() => _error = 'El link debe empezar por https://');
        return;
      }
    } else if (_file == null || _file!.path == null) {
      setState(() => _error = _type == ContentType.video
          ? 'Elige un archivo o pega un link.'
          : 'Elige el archivo principal.');
      return;
    }
"""),
  ("""      final main = _file!;
      final mediaPath = '${_type.name}/${ts}_${_safe(main.name)}';
      await db.storage.from('media').upload(
            mediaPath,
            File(main.path!),
            fileOptions: FileOptions(
                contentType: _mime[_ext(main.name)], upsert: false),
          );
      uploadedMedia = mediaPath;
""", """      // Con link no se sube nada a 'media': se guarda la dirección.
      final main = link.isEmpty ? _file : null;
      var mediaPath = link;
      if (main != null) {
        mediaPath = '${_type.name}/${ts}_${_safe(main.name)}';
        await db.storage.from('media').upload(
              mediaPath,
              File(main.path!),
              fileOptions: FileOptions(
                  contentType: _mime[_ext(main.name)], upsert: false),
            );
        uploadedMedia = mediaPath;
      }
"""),
  ("""            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _pickCover,""", """            if (_type == ContentType.video) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _link,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(
                    labelText: 'O pega un link (YouTube, Vimeo, Drive...)',
                    helperText: 'Para videos largos. Si hay link, no se sube el archivo.',
                    border: OutlineInputBorder()),
              ),
            ],
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _pickCover,"""),
 ],
 "lib/widgets/media_preview.dart": [
  ("  if (path == null || path.isEmpty) return null;\n",
   "  if (path == null || path.isEmpty) return null;\n  if (item.isLink) return path;\n"),
  ("          case ContentType.video:\n",
   """          case ContentType.video:
            // YouTube, Vimeo, Drive, etc. no se reproducen con video_player.
            final file = Uri.parse(url).path.toLowerCase();
            if (item.isLink && !RegExp(r'\\.(mp4|mov|m4v)$').hasMatch(file)) {
              return _LinkPreview(item: item, url: url);
            }
"""),
  ("// ------------------------------------------------------------- Imagen\n",
   """// ------------------------------------------------------- Link externo

class _LinkPreview extends StatelessWidget {
  final ContentItem item;
  final String url;
  const _LinkPreview({required this.item, required this.url});

  @override
  Widget build(BuildContext context) => Column(children: [
        _CoverFit(item: item, height: 260),
        Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: () => launchUrl(Uri.parse(url),
                mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Ver video completo'),
            style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: AloColors.violet),
          ),
        ),
      ]);
}

// ------------------------------------------------------------- Imagen
"""),
 ],
}

nuevos = {}
for ruta, pares in CAMBIOS.items():
    texto = Path(ruta).read_text(encoding="utf-8")
    for viejo, nuevo in pares:
        if texto.count(viejo) != 1:
            raise SystemExit(f"No aplicado. En {ruta} no encontre:\n{viejo}")
        texto = texto.replace(viejo, nuevo)
    nuevos[ruta] = texto
for ruta, texto in nuevos.items():
    Path(ruta).write_text(texto, encoding="utf-8")
    print("OK", ruta)
