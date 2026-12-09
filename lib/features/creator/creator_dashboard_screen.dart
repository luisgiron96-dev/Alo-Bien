import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase_config.dart';
import '../../core/theme.dart';
import '../../models/content_item.dart';
import '../../widgets/content_detail_sheet.dart';
import '../../widgets/cover_image.dart';
import 'upload_content_screen.dart';
import 'banners_screen.dart';
import 'edit_content_screen.dart';

class CreatorDashboardScreen extends StatefulWidget {
  const CreatorDashboardScreen({super.key});
  @override
  State<CreatorDashboardScreen> createState() => _CreatorDashboardScreenState();
}

class _CreatorDashboardScreenState extends State<CreatorDashboardScreen> {
  late Future<List<ContentItem>> _future = _load();

  // El servidor solo devuelve borradores si el rol es 'creator' (RLS).
  Future<List<ContentItem>> _load() async {
    final rows =
        await db.from('content').select().order('created_at', ascending: false);
    return rows.map(ContentItem.fromMap).toList();
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    // OJO: las llaves { } son importantes. Con "=>" Flutter lanza un error
    // porque setState no acepta que se le devuelva un Future.
    setState(() {
      _future = _load();
    });
    try {
      await _future;
    } catch (_) {
      // Si falla la recarga, el FutureBuilder muestra su propio mensaje.
    }
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _openUpload() async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const UploadContentScreen()),
    );
    if (ok == true) {
      await _refresh();
      _toast('Publicación guardada.');
    }
  }

  Future<void> _edit(ContentItem item) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => EditContentScreen(item: item)),
    );
    if (ok == true) {
      await _refresh();
      _toast('Cambios guardados.');
    }
  }

  Future<void> _setStatus(ContentItem item, bool publish) async {
    try {
      await db
          .from('content')
          .update({'status': publish ? 'published' : 'draft'}).eq('id', item.id);
    } catch (_) {
      _toast('No se pudo cambiar el estado.');
      return;
    }
    await _refresh();
    _toast(publish ? 'Contenido publicado.' : 'Contenido despublicado.');
  }

  Future<void> _delete(ContentItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar contenido'),
        content: Text('¿Eliminar "${item.title}"? Esta acción no se puede deshacer.'),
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
    if (ok != true) return;

    // 1) Se borra la fila. Si la base de datos no da permiso, no borra nada
    //    y lo avisamos.
    try {
      final deleted =
          await db.from('content').delete().eq('id', item.id).select();
      if (deleted.isEmpty) {
        _toast('No se pudo eliminar: falta el permiso de eliminación en Supabase.');
        return;
      }
    } on PostgrestException catch (e) {
      _toast('No se pudo eliminar: ${e.message}');
      return;
    } catch (e) {
      _toast('No se pudo eliminar. Revisa tu conexión.');
      return;
    }

    // 2) Se borran los archivos. Si fallan, el contenido ya quedó eliminado.
    try {
      if (item.filePath != null && item.filePath!.isNotEmpty) {
        await db.storage.from('media').remove([item.filePath!]);
      }
      if (item.coverPath != null && item.coverPath!.isNotEmpty) {
        await db.storage
            .from('covers')
            .remove([item.coverPath!, 'push/${item.coverPath!}.jpg']);
      }
    } catch (_) {}

    // 3) Se recarga la lista y se avisa.
    await _refresh();
    _toast('Contenido eliminado.');
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: FutureBuilder<List<ContentItem>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ListView(children: const [
              Padding(
                padding: EdgeInsets.all(32),
                child: Text('No pudimos cargar tus publicaciones.'),
              ),
            ]);
          }
          final items = snap.data ?? [];
          final published = items.where((i) => i.status == 'published').length;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('Panel de creador',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _openUpload,
                icon: const Icon(Icons.cloud_upload_rounded),
                label: const Text('Subir contenido'),
                style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: AloColors.violet),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const BannersScreen())),
                icon: const Icon(Icons.view_carousel_rounded),
                label: const Text('Administrar banners'),
              ),
              const SizedBox(height: 14),
              Row(children: [
                _Stat(label: 'Total', value: items.length),
                const SizedBox(width: 10),
                _Stat(label: 'Publicados', value: published),
                const SizedBox(width: 10),
                _Stat(label: 'Borradores', value: items.length - published),
              ]),
              const SizedBox(height: 20),
              const Text('Mis publicaciones',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              if (items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text('Aún no hay publicaciones.'),
                ),
              for (final item in items)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap: () => showContentDetail(context, item),
                  leading: SizedBox(
                    width: 52,
                    height: 52,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: CoverImage(item: item),
                    ),
                  ),
                  title: Text(item.title,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                      '${item.section.title} • ${item.type.label} • ${item.dateLabel}'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    _StatusChip(published: item.status == 'published'),
                    PopupMenuButton<String>(
                      onSelected: (v) {
                        if (v == 'edit') {
                          _edit(item);
                        } else if (v == 'publish') {
                          _setStatus(item, true);
                        } else if (v == 'delete') {
                          _delete(item);
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                            value: 'edit', child: Text('Editar')),
                        if (item.status != 'published')
                          const PopupMenuItem(
                              value: 'publish', child: Text('Publicar')),
                        const PopupMenuItem(
                            value: 'delete', child: Text('Eliminar')),
                      ],
                    ),
                  ]),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final int value;
  const _Stat({required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: AloColors.bgDeep,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(children: [
            Text('$value',
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 12)),
          ]),
        ),
      );
}

class _StatusChip extends StatelessWidget {
  final bool published;
  const _StatusChip({required this.published});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: published ? AloColors.violet : Colors.white12,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(published ? 'Publicado' : 'Borrador',
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
      );
}