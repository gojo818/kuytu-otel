"""Kodda geçen ama lang/ui.json'da olmayan Türkçe metinleri listeler"""
import re, json, glob, os
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
p = R + "/lang/ui.json"; U = json.load(open(p)) if os.path.exists(p) else {}
seen = {}
for f in sorted(glob.glob(R + "/scripts/*.gd")):
    for l in open(f):
        if l.strip().startswith("#") or "ShaderMaterial" in l: continue
        for s in re.findall(r'"((?:[^"\\]|\\.)*)"', l.split(" ##")[0]):
            s = s.replace("\\n", "\n").replace('\\"', '"').replace("\\'", "'")
            if re.search(r"[çğıöşüÇĞİÖŞÜ]", s) or re.search(r"[A-ZÇĞİÖŞÜ]{3}|[a-z] [a-z]|^[A-Z][a-z]+[ .:!]", s): seen.setdefault(s, os.path.basename(f))
miss = {s: f for s, f in seen.items() if s not in U}
for s, f in miss.items(): print(f, repr(s))
bad = [k for k, v in U.items() if len(v) != 3 or any(sorted(re.findall(r"%\w", k)) != sorted(re.findall(r"%\w", x)) for x in v)]
print(len(U), "çeviri,", len(miss), "eksik, hatalı:", bad)
