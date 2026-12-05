# Regenerates glyphs.json from the system Unicode/CLDR data (unicode-ucd, cldr-emoji-annotation):
#   python3 gen-glyphs.py glyphs.json
import json, re, sys, html
from xml.etree import ElementTree as ET

CLDR = "/usr/share/unicode/cldr/common"
UCD = "/usr/share/unicode/ucd"
out = sys.argv[1]

def ranges(path, prop):
    cps = set()
    for line in open(path):
        line = line.split("#")[0].strip()
        if not line:
            continue
        r, p = [s.strip() for s in line.split(";")]
        if p != prop:
            continue
        a, _, b = r.partition("..")
        cps.update(range(int(a, 16), int(b or a, 16) + 1))
    return cps

emoji = ranges(f"{UCD}/emoji/emoji-data.txt", "Emoji")
presentation = ranges(f"{UCD}/emoji/emoji-data.txt", "Emoji_Presentation")
components = ranges(f"{UCD}/emoji/emoji-data.txt", "Emoji_Component")
skin = set(range(0x1F3FB, 0x1F400))

entries, seen = [], set()

def add(ch, name, keywords, kind):
    base = ch.replace("️", "")
    if base in seen:
        return
    seen.add(base)
    if kind == "emoji" and len(ch) == 1 and ord(ch) not in presentation:
        ch += "️"
    kw = [k for k in keywords if k.lower() not in name.lower()]
    entries.append({"c": ch, "n": name, "k": " ".join(kw), "t": kind})

for f in ("annotations", "annotationsDerived"):
    root = ET.parse(f"{CLDR}/{f}/en.xml").getroot()
    names, kws, order = {}, {}, []
    for a in root.iter("annotation"):
        cp = a.get("cp")
        if a.get("type") == "tts":
            names[cp] = a.text
        else:
            kws[cp] = [k.strip() for k in (a.text or "").split("|")]
            order.append(cp)
    for cp in order:
        cps = [ord(c) for c in cp]
        if any(c in skin for c in cps) or cp not in names:
            continue
        if len(cps) == 1 and cps[0] in components and cps[0] not in presentation:
            continue
        kind = "emoji" if any(c in emoji and c > 0x7F for c in cps) and not (len(cps) == 1 and cps[0] < 0x2000 and cps[0] not in presentation and cps[0] not in (0xA9, 0xAE)) else "symbol"
        if kind == "symbol" and len(cps) == 1 and cps[0] < 0x80:
            continue
        add(cp, names[cp], kws.get(cp, []), kind)

# Symbol blocks CLDR doesn't annotate (Greek, arrows, math, technical...).
BLOCKS = [(0x00A1, 0x00BF), (0x00D7, 0x00D7), (0x00F7, 0x00F7), (0x0391, 0x03C9),
          (0x2010, 0x205E), (0x2070, 0x209C), (0x20A0, 0x20C0), (0x2100, 0x214F),
          (0x2150, 0x218B), (0x2190, 0x21FF), (0x2200, 0x22FF), (0x2300, 0x23FF),
          (0x2460, 0x24FF), (0x25A0, 0x25FF), (0x2600, 0x26FF), (0x2700, 0x27BF),
          (0x27C0, 0x27EF), (0x27F0, 0x27FF), (0x2900, 0x297F), (0x2A00, 0x2AFF),
          (0x2B00, 0x2BFF)]
for line in open(f"{UCD}/UnicodeData.txt"):
    f = line.split(";")
    cp, name, cat = int(f[0], 16), f[1], f[2]
    if name.startswith("<") or cat.startswith(("C", "Z", "M")):
        continue
    if any(a <= cp <= b for a, b in BLOCKS):
        add(chr(cp), name.lower(), [], "emoji" if cp in presentation else "symbol")

ALIASES = {"⌘": "command cmd super mac", "⌥": "option alt mac", "⇧": "shift", "⌃": "control ctrl",
           "⏎": "enter return", "↵": "enter return", "⌫": "backspace delete", "⌦": "delete forward",
           "⎋": "escape esc", "⇥": "tab", "λ": "lambda", "Λ": "lambda", "°": "degree", "×": "times multiply",
           "÷": "divide", "≠": "not equal", "≈": "approximately", "≤": "less equal", "≥": "greater equal",
           "∞": "infinity", "√": "square root", "µ": "micro", "—": "em dash", "–": "en dash", "…": "ellipsis dots",
           "•": "bullet dot", "✓": "check tick", "✔": "check tick", "✗": "cross x", "→": "arrow right"}
for e in entries:
    extra = ALIASES.get(e["c"].replace("\ufe0f", ""))
    if extra:
        e["k"] = (e["k"] + " " + extra).strip()
entries.sort(key=lambda e: e["t"] != "emoji")

json.dump(entries, open(out, "w"), ensure_ascii=False, separators=(",", ":"))
print(len(entries), sum(e["t"] == "emoji" for e in entries), "emoji")
