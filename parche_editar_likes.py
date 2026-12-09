from pathlib import Path

EDITAR = r"""import 'dart:io';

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
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final f = await FilePicker.pickFile(type: FileType.image);
    if (mounted && f != null) setState(() => _cover = f.path);
  }

  void _msg(String t) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(t)));

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) return _msg('Escribe un título.');
    setState(() => _busy = true);
    try {
      final data = <String, dynamic>{
        'title': _title.text.trim(),
        'description': _desc.text.trim(),
      };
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
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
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
"""

SOCIAL = r"""import 'package:flutter/material.dart';

import '../core/supabase_config.dart';
import '../core/theme.dart';

/// Like con el logo de ALO BIEN y comentarios de máximo 50 caracteres.
class LikesComments extends StatefulWidget {
  final Object contentId;
  const LikesComments({super.key, required this.contentId});
  @override
  State<LikesComments> createState() => _State();
}

class _State extends State<LikesComments> {
  final _text = TextEditingController();
  int _likes = 0;
  bool _liked = false, _busy = false;
  List<Map<String, dynamic>> _comments = [];

  String? get _uid => db.auth.currentUser?.id;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final count = await db
          .from('content_likes')
          .count()
          .eq('content_id', widget.contentId);
      final mine = await db
          .from('content_likes')
          .select()
          .eq('content_id', widget.contentId)
          .eq('user_id', _uid!);
      final rows = await db
          .from('content_comments')
          .select()
          .eq('content_id', widget.contentId)
          .order('created_at', ascending: false)
          .limit(30);
      if (!mounted) return;
      setState(() {
        _likes = count;
        _liked = mine.isNotEmpty;
        _comments = rows;
      });
    } catch (_) {
      _error('No se pudieron cargar likes y comentarios.');
    }
  }

  void _error(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
      await _load();
    } catch (_) {
      _error('No se pudo guardar. Revisa tu conexión.');
    }
    _busy = false;
  }

  Future<void> _toggle() => _run(() async {
        if (_liked) {
          await db
              .from('content_likes')
              .delete()
              .eq('content_id', widget.contentId)
              .eq('user_id', _uid!);
        } else {
          await db
              .from('content_likes')
              .insert({'content_id': widget.contentId});
        }
      });

  Future<void> _send() => _run(() async {
        final body = _text.text.trim();
        if (body.isEmpty) return;
        await db
            .from('content_comments')
            .insert({'content_id': widget.contentId, 'body': body});
        _text.clear();
      });

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: 16),
        Row(children: [
          InkWell(
            onTap: _toggle,
            borderRadius: BorderRadius.circular(24),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: _liked ? AloColors.violet : Colors.white10,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Image.asset('assets/images/logo.png', height: 24),
            ),
          ),
          const SizedBox(width: 10),
          Text('$_likes me gusta'),
        ]),
        const SizedBox(height: 12),
        TextField(
          controller: _text,
          maxLength: 50,
          onSubmitted: (_) => _send(),
          decoration: InputDecoration(
              hintText: 'Deja un comentario corto',
              suffixIcon: IconButton(
                  onPressed: _send, icon: const Icon(Icons.send_rounded))),
        ),
        for (final c in _comments)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(c['body'] as String),
            trailing: c['user_id'] == _uid
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () => _run(() async {
                          await db
                              .from('content_comments')
                              .delete()
                              .eq('id', c['id'] as Object);
                        }))
                : null,
          ),
      ]);
}
"""

D = "lib/features/creator/creator_dashboard_screen.dart"
S = "lib/widgets/content_detail_sheet.dart"
CAMBIOS = {
 D: [
  ("import 'upload_content_screen.dart';\n",
   "import 'upload_content_screen.dart';\nimport 'edit_content_screen.dart';\n"),
  ("  Future<void> _setStatus(", """  Future<void> _edit(ContentItem item) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => EditContentScreen(item: item)),
    );
    if (ok == true) {
      await _refresh();
      _toast('Cambios guardados.');
    }
  }

  Future<void> _setStatus("""),
  ("""                        if (v == 'toggle') {
                          _setStatus(item, item.status != 'published');
""", """                        if (v == 'edit') {
                          _edit(item);
                        } else if (v == 'publish') {
                          _setStatus(item, true);
"""),
  ("""                        PopupMenuItem(
                          value: 'toggle',
                          child: Text(item.status == 'published'
                              ? 'Despublicar'
                              : 'Publicar'),
                        ),
""", """                        const PopupMenuItem(
                            value: 'edit', child: Text('Editar')),
                        if (item.status != 'published')
                          const PopupMenuItem(
                              value: 'publish', child: Text('Publicar')),
"""),
 ],
 S: [
  ("import 'content_card.dart';\n",
   "import 'content_card.dart';\nimport 'likes_comments.dart';\n"),
  ("        controller: controller,\n",
   "        controller: controller,\n        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),\n"),
  ("                  style: const TextStyle(height: 1.5, color: Colors.white70),\n                ),\n",
   "                  style: const TextStyle(height: 1.5, color: Colors.white70),\n                ),\n                LikesComments(contentId: item.id),\n"),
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
nuevos["lib/features/creator/edit_content_screen.dart"] = EDITAR
nuevos["lib/widgets/likes_comments.dart"] = SOCIAL
for ruta, texto in nuevos.items():
    Path(ruta).write_text(texto, encoding="utf-8")
    print("OK", ruta)
