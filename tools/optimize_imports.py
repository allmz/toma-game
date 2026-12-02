"""Переводит все текстуры проекта в сжатый VRAM-формат (в разы меньше видеопамяти) и
ограничивает разрешение текстур персонажей. Удаляет старые импортированные копии, чтобы
Godot переимпортировал их при следующем запуске (`--import`).

    python3 tools/optimize_imports.py [путь_к_проекту]
"""
import os
import re
import sys

root = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), ".."))
changed = 0
for dirpath, dirnames, files in os.walk(root):
    if ".godot" in dirpath or ".git" in dirpath:
        continue
    for f in files:
        if not f.endswith(".import"):
            continue
        p = os.path.join(dirpath, f)
        s = open(p, encoding="utf-8").read()
        if 'importer="texture"' not in s:
            continue
        src = f[:-len(".import")]
        rel = os.path.relpath(p, root)
        limit = 0
        if rel.startswith("assets/characters/"):
            limit = 2048 if src.startswith("toma_") else 1024
        new = re.sub(r"compress/mode=\d+", "compress/mode=2", s)
        new = re.sub(r"mipmaps/generate=\w+", "mipmaps/generate=true", new)
        new = re.sub(r"process/size_limit=\d+", "process/size_limit=%d" % limit, new)
        if new == s:
            continue
        open(p, "w", encoding="utf-8").write(new)
        changed += 1
        # удалить старые импортированные файлы → Godot импортирует заново
        for dest in re.findall(r'"res://(\.godot/imported/[^"]+)"', s):
            base = os.path.join(root, dest)
            for cand in (base, re.sub(r"\.(s3tc|etc2|bptc|astc)?\.?ctex$", ".md5", base)):
                if os.path.exists(cand):
                    try:
                        os.remove(cand)
                    except OSError:
                        pass
        m = re.search(r'path(?:\.\w+)?="res://(\.godot/imported/[^"]+?)(?:\.\w+)?\.ctex"', s)
        if m:
            md5 = os.path.join(root, m.group(1) + ".md5")
            if os.path.exists(md5):
                try:
                    os.remove(md5)
                except OSError:
                    pass
print("texture imports updated:", changed)
