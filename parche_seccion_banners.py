from pathlib import Path

H = Path("lib/features/home/home_screen.dart")
t = H.read_text(encoding="utf-8")

if "_esBanner" in t:
    raise SystemExit("Este cambio ya estaba aplicado.")

CAMBIOS = [
    (
        "          for (final sec in rowSections) (sec.title, of(sec)),\n"
        "        ].where((r) => r.$2.isNotEmpty).toList();\n",
        "          for (final sec in rowSections)\n"
        "            (sec.title, of(sec).where((i) => !_esBanner(i)).toList()),\n"
        "          ('Banners', items.where((i) => _esBanner(i)).toList()),\n"
        "        ].where((r) => r.$2.isNotEmpty).toList();\n",
    ),
    (
        "class _Hero extends StatelessWidget {\n",
        "/// Los banners se publican como imagenes con la categoria Banners.\n"
        "bool _esBanner(ContentItem i) =>\n"
        "    (i.category ?? '').trim().toLowerCase() == 'banners';\n"
        "\n"
        "class _Hero extends StatelessWidget {\n",
    ),
]

for viejo, nuevo in CAMBIOS:
    if t.count(viejo) != 1:
        raise SystemExit("No aplicado, no encuentro este texto:\n" + viejo)
    t = t.replace(viejo, nuevo)

H.write_text(t, encoding="utf-8")
print("OK", H)
