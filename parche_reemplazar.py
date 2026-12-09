from pathlib import Path

ruta = Path("lib/features/creator/edit_content_screen.dart")
texto = ruta.read_text(encoding="utf-8")
if "_pickFile" in texto:
    raise SystemExit("Ya estaba aplicado.")

CAMBIOS = [
 ("  String? _cover;\n", """  String? _cover;
  String? _file;
  final _link = TextEditingController();
"""),
 ("    _desc.dispose();\n", "    _desc.dispose();\n    _link.dispose();\n"),
 ("  void _msg(String t)", """  Future<void> _pickFile() async {
    final f = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: switch (widget.item.type) {
        ContentType.video => ['mp4', 'mov', 'm4v'],
        ContentType.image => ['jpg', 'jpeg', 'png', 'webp'],
        ContentType.pdf => ['pdf'],
        _ => ['mp3', 'wav'],
      },
    );
    if (f == null || f.path == null || !mounted) return;
    if (File(f.path!).lengthSync() > 50 * 1024 * 1024) {
      return _msg('El archivo supera los 50 MB.');
    }
    setState(() => _file = f.path);
  }

  void _msg(String t)"""),
 ("    setState(() => _busy = true);\n", """    final link = _link.text.trim();
    if (_file == null && link.isNotEmpty && !link.startsWith('https://')) {
      return _msg('El link debe empezar por https://');
    }
    setState(() => _busy = true);
    String? subido;
"""),
 ("      if (_cover != null) {\n", """      if (_file != null) {
        final ext = _file!.split('.').last.toLowerCase();
        final path = '${widget.item.type.name}/'
            '${DateTime.now().millisecondsSinceEpoch}.$ext';
        await db.storage.from('media').upload(path, File(_file!));
        subido = path;
        data['file_path'] = path;
        // En una imagen, la portada es la misma imagen.
        if (widget.item.type == ContentType.image) _cover ??= _file;
      } else if (link.isNotEmpty) {
        data['file_path'] = link;
      }
      if (_cover != null) {
"""),
 ("      if (mounted) Navigator.pop(context, true);\n", """      // Ya guardado: se borra el archivo anterior para no gastar espacio.
      final antes = widget.item.filePath;
      if (data.containsKey('file_path') &&
          antes != null &&
          !antes.startsWith('https://')) {
        try {
          await db.storage.from('media').remove([antes]);
        } catch (_) {}
      }
      if (mounted) Navigator.pop(context, true);
"""),
 ("    } catch (e) {\n      if (!mounted) return;\n", """    } catch (e) {
      if (subido != null) {
        try {
          await db.storage.from('media').remove([subido]);
        } catch (_) {}
      }
      if (!mounted) return;
"""),
 ("          OutlinedButton.icon(\n", """          OutlinedButton.icon(
              onPressed: _busy ? null : _pickFile,
              icon: const Icon(Icons.swap_horiz_rounded),
              label: Text(_file == null
                  ? 'Reemplazar archivo'
                  : 'Nuevo archivo elegido')),
          if (widget.item.type == ContentType.video) ...[
            const SizedBox(height: 12),
            TextField(
                controller: _link,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                    labelText: 'O pega un link nuevo')),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
"""),
]
for viejo, nuevo in CAMBIOS:
    if texto.count(viejo) != 1:
        raise SystemExit("No aplicado. No encontre: " + viejo)
    texto = texto.replace(viejo, nuevo)
ruta.write_text(texto, encoding="utf-8")
print("OK", ruta)
