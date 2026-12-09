import 'package:flutter/material.dart';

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
    } catch (e) {
      debugPrint('ALOBIEN: $e');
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
    } catch (e) {
      debugPrint('ALOBIEN: $e');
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
