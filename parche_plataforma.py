# Ejecutar desde la raíz del proyecto:  python parche_plataforma.py
# Agrega "ALO BIEN plataforma" en la pestaña Más (abre la página de inicio del sitio).
from pathlib import Path

ruta = Path("lib/features/more/more_screen.dart")
viejo = "        const _Header('ALO BIEN'),\n"
nuevo = viejo + """        _Tile(
          icon: Icons.language_rounded,
          title: 'ALO BIEN plataforma',
          subtitle: 'Visita alobienplataforma.com',
          onTap: () => _web(context,
              const Section('ALO BIEN plataforma', Icons.language_rounded, '/')),
        ),
"""

texto = ruta.read_text(encoding="utf-8")
if "'ALO BIEN plataforma'" in texto:
    raise SystemExit("Ya estaba aplicado.")
if texto.count(viejo) != 1:
    raise SystemExit("No aplicado: no encontré el encabezado 'ALO BIEN'.")
ruta.write_text(texto.replace(viejo, nuevo), encoding="utf-8")
print("OK", ruta)
