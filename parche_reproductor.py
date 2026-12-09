from pathlib import Path

ruta = Path("lib/widgets/media_preview.dart")
t = ruta.read_text(encoding="utf-8")
if "_embed(" in t:
    raise SystemExit("Ya estaba aplicado.")
ini = t.find("class _LinkPreview extends")
fin = t.find("// ------------------------------------------------------------- Imagen")
if ini < 0 or fin < ini:
    raise SystemExit("No aplicado: no encontre _LinkPreview.")

NUEVO = r"""/// Direccion del reproductor incrustable, o null si el sitio no se reconoce.
String? _embed(String url) {
  String? id(String patron) => RegExp(patron).firstMatch(url)?.group(1);
  final yt = id(r'(?:youtu\.be/|youtube\.com/(?:watch\?(?:.*&)?v=|shorts/|live/|embed/))([\w-]{11})');
  if (yt != null) return 'https://www.youtube.com/embed/$yt?playsinline=1&rel=0';
  final vm = RegExp(r'vimeo\.com/(\d+)(?:/(\w+))?').firstMatch(url);
  if (vm != null) {
    final h = vm.group(2);
    return 'https://player.vimeo.com/video/${vm.group(1)}${h == null ? '' : '?h=$h'}';
  }
  final dr = id(r'drive\.google\.com/file/d/([\w-]+)');
  if (dr != null) return 'https://drive.google.com/file/d/$dr/preview';
  final tk = id(r'tiktok\.com/.*/video/(\d+)');
  if (tk != null) return 'https://www.tiktok.com/player/v1/$tk';
  return null;
}

class _LinkPreview extends StatefulWidget {
  final ContentItem item;
  final String url;
  const _LinkPreview({required this.item, required this.url});
  @override
  State<_LinkPreview> createState() => _LinkPreviewState();
}

class _LinkPreviewState extends State<_LinkPreview> {
  WebViewController? _web;

  @override
  void initState() {
    super.initState();
    final src = _embed(widget.url);
    if (src == null) return;
    // YouTube exige saber desde donde se incrusta (baseUrl / referrer).
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..loadHtmlString('''
<meta name="viewport" content="width=device-width, initial-scale=1">
<body style="margin:0;background:#000">
<iframe src="$src" style="border:0;width:100vw;height:100vh"
 referrerpolicy="strict-origin-when-cross-origin"
 allow="autoplay; encrypted-media; picture-in-picture"></iframe>
</body>''', baseUrl: 'https://alobienplataforma.com');
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        if (_web != null)
          AspectRatio(
              aspectRatio: 16 / 9, child: WebViewWidget(controller: _web!))
        else
          _CoverFit(item: widget.item, height: 260),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => launchUrl(Uri.parse(widget.url),
                    mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('Abrir enlace'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: widget.url));
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Enlace copiado.')));
                },
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Copiar enlace'),
              ),
            ),
          ]),
        ),
      ]);
}

"""
t = t[:ini] + NUEVO + t[fin:]
t = t.replace("import 'package:flutter/material.dart';\n",
              "import 'package:flutter/material.dart';\nimport 'package:flutter/services.dart';\n")
ruta.write_text(t, encoding="utf-8")
print("OK", ruta)
