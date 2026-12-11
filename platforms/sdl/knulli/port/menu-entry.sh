#!/bin/bash
# Gives PolyBrik a name, description and picture in KNULLI's Ports list.
# Run once on the device (over SSH) from the installed folder:  bash /userdata/roms/ports/polybrik/menu-entry.sh
# It adds or completes one <game> entry in roms/ports/gamelist.xml and leaves every other entry alone.
# The previous file is kept as gamelist.xml.polybrik-backup. Safe to run again.
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
PORTS="$(dirname "$HERE")"
LIST="${1:-$PORTS/gamelist.xml}"
# EmulationStation holds the list in memory and writes its own copy of an entry back when asked to
# reload, which would undo the change made here. So: reload once to flush what it holds, change the
# file, reload again to show it. If it is not running, both calls fail and the file is still changed.
es_reload() { curl -s -m 5 http://127.0.0.1:1234/reloadgames >/dev/null 2>&1 && sleep 5 || true; }
es_reload
command -v python3 >/dev/null || { echo "python3 not found: add the entry from gamelist-entry.xml by hand"; exit 1; }
python3 - "$LIST" "$HERE/gamelist-entry.xml" <<'PY'
import os, shutil, sys
import xml.etree.ElementTree as ET
path, entry_path = sys.argv[1], sys.argv[2]
entry = ET.parse(entry_path).getroot()
want = entry.findtext("path")
if os.path.exists(path) and os.path.getsize(path) > 0:
    tree = ET.parse(path)          # a broken file raises here, before anything is written
    root = tree.getroot()
    if root.tag != "gameList":
        sys.exit("%s: root element is <%s>, not <gameList>; nothing changed" % (path, root.tag))
else:
    root = ET.Element("gameList")
    tree = ET.ElementTree(root)
game = next((g for g in root.findall("game") if g.findtext("path") == want), None)
if game is None:
    game = ET.SubElement(root, "game")
    ET.SubElement(game, "path").text = want
changed = False
for field in entry:
    if field.tag == "path":
        continue
    node = game.find(field.tag)
    if node is None:
        node = ET.SubElement(game, field.tag)
    if node.text != field.text:
        node.text = field.text
        changed = True
if not changed:
    print("menu entry already up to date")
    sys.exit(0)
if os.path.exists(path):
    shutil.copyfile(path, path + ".polybrik-backup")
if hasattr(ET, "indent"):
    ET.indent(tree, space="\t")
tmp = path + ".polybrik-new"
tree.write(tmp, encoding="utf-8", xml_declaration=True)
os.replace(tmp, path)
print("menu entry written to " + path)
PY
es_reload
