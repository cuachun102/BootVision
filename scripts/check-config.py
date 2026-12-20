#!/usr/bin/env python3
"""Static consistency check: every key in Root.plist must be read by BVPreferences (or the Settings controller)."""
import plistlib, re, sys, os
root = os.path.join(os.path.dirname(__file__), "..")
plist = plistlib.load(open(f"{root}/BootVisionPrefs/Resources/Root.plist", "rb"))
keys = {i["key"] for i in plist["items"] if "key" in i}
src = open(f"{root}/Sources/Core/BVPreferences.m").read()
read = set(re.findall(r'(?:ForKey|BVRaw)\(?:?@?"?', src) and re.findall(r'@"([A-Za-z]+)"', src))
missing = sorted(k for k in keys if k not in read)
print("plist keys:", len(keys), "| not read by tweak:", missing or "none")
for lang in ("en", "vi"):
    s = open(f"{root}/BootVisionPrefs/Resources/{lang}.lproj/BVLocalizable.strings", encoding="utf-8").read()
    names = set(re.findall(r'^"(.*?)" =', s, re.M))
    lab = {i["label"] for i in plist["items"] if "label" in i}
    print(lang, "untranslated labels:", sorted(lab - names) or "none")
bad = bool(missing)
for lang in ("en", "vi"):
    s = open(f"{root}/BootVisionPrefs/Resources/{lang}.lproj/BVLocalizable.strings", encoding="utf-8").read()
    names = set(re.findall(r'^"(.*?)" =', s, re.M))
    if {i["label"] for i in plist["items"] if "label" in i} - names: bad = True
for need in ("streamExperimental", "overlaySecure", "overlayLevel", "resetFailsafe", "resetSettings"):
    if not any(i.get("key") == need or i.get("action") == need for i in plist["items"]): print("missing control:", need); bad = True
sys.exit(1 if bad else 0)
