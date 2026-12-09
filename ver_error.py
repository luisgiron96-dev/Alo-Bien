from pathlib import Path
p = Path("lib/widgets/likes_comments.dart")
t = p.read_text(encoding="utf-8")
t = t.replace("} catch (_) {\n      _error('No se pud", "} catch (e) {\n      debugPrint('ALOBIEN: $e');\n      _error('No se pud")
p.write_text(t, encoding="utf-8")
