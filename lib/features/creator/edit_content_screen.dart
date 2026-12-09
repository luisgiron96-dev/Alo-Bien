import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/supabase_config.dart';
import '../../models/content_item.dart';

class EditContentScreen extends StatefulWidget {
  final ContentItem item;
  const EditContentScreen({super.key, required this.item});
  @override
  State<EditContentScreen> createState() => _EditState();
}

class _EditState extends State<EditContentScreen> {
  late final _title = TextEditingController(text: widget.item.title);
  late final _desc = TextEditingController(text: widget.item.description ?? '');
  String? _cover;
  String? _file;
  final _link = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _link.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final f = await FilePicker.pickFile(type: FileType.image);
    if (mounted && f != null) setState(() => _cover = f.path);
  }

  Future<void> _pickFile() async {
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

  void _msg(String t) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(t)));

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) return _msg('Escribe un título.');
    final link = _link.text.trim();
    if (_file == null && link.isNotEmpty && !link.startsWith('https://')) {
      return _msg('El link debe empezar por https://');
    }
    setState(() => _busy = true);
    String? subido;
    try {
      final data = <String, dynamic>{
        'title': _title.text.trim(),
        'description': _desc.text.trim(),
      };
      if (_file != null) {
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
        final ext = _cover!.split('.').last.toLowerCase();
        final path = 'edit/${DateTime.now().millisecondsSinceEpoch}.$ext';
        await db.storage.from('covers').upload(path, File(_cover!));
        data['cover_path'] = path;
      }
      final rows = await db
          .from('content')
          .update(data)
          .eq('id', widget.item.id)
          .select();
      if (rows.isEmpty) throw Exception('sin permiso');
      // Ya guardado: se borra el archivo anterior para no gastar espacio.
      final antes = widget.item.filePath;
      if (data.containsKey('file_path') &&
          antes != null &&
          !antes.startsWith('https://')) {
        try {
          await db.storage.from('media').remove([antes]);
        } catch (_) {}
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (subido != null) {
        try {
          await db.storage.from('media').remove([subido]);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() => _busy = false);
      _msg('No se pudo guardar: $e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Editar publicación')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'Título')),
          const SizedBox(height: 12),
          TextField(
              controller: _desc,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Descripción')),
          const SizedBox(height: 12),
          OutlinedButton.icon(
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
              onPressed: _busy ? null : _pick,
              icon: const Icon(Icons.image_rounded),
              label: Text(_cover == null ? 'Cambiar portada' : 'Portada elegida')),
          const SizedBox(height: 16),
          FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Guardando...' : 'Guardar cambios')),
        ]),
      );
}
