import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/social_links.dart';

/// Banner de redes: la imagen, con una zona tocable sobre cada icono.
class SocialBanner extends StatelessWidget {
  const SocialBanner({super.key});

  // Centro horizontal de cada icono, en pixeles de la imagen (1599 x 664).
  static const _x = [458.0, 629.0, 803.0, 980.0, 1151.0];

  Future<void> _open(BuildContext context, SocialLink s) async {
    if (!s.hasLink) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('El enlace de ${s.label} estará disponible pronto.')));
      return;
    }
    await launchUrl(Uri.parse(s.url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: AspectRatio(
          aspectRatio: 1599 / 664,
          child: LayoutBuilder(builder: (context, box) {
            final k = box.maxWidth / 1599;
            return ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(children: [
                Positioned.fill(
                    child: Image.asset('assets/images/banner_redes.jpg',
                        fit: BoxFit.cover)),
                for (var i = 0; i < SocialLinks.all.length; i++)
                  Positioned(
                    left: (_x[i] - 85) * k,
                    top: 375 * k,
                    width: 170 * k,
                    height: 170 * k,
                    child: Semantics(
                      button: true,
                      label: SocialLinks.all[i].label,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _open(context, SocialLinks.all[i]),
                      ),
                    ),
                  ),
              ]),
            );
          }),
        ),
      );
}
