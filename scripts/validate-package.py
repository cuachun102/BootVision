#!/usr/bin/env python3
"""Validates a BootVision RootHide package. Exit status is non-zero if ANY required check fails.

Usage:  validate-package.py --deb packages/x.deb      (extracts with Python, no dpkg needed)
        validate-package.py --root /path/to/extracted (directory containing DEBIAN/ is optional with --control)
Checks Mach-O validity, arch/subtype (arm64e NEW ABI), file type, platform, deployment target, code signature,
load commands, linked frameworks, RootHide path hygiene, Debian metadata, Theos layout and PreferenceLoader resources.
"""
import argparse, io, os, plistlib, re, struct, sys, tarfile, tempfile

FAILS, WARNS, OKS = [], [], []
def ok(m): OKS.append(m); print("  ok    ", m)
def fail(m): FAILS.append(m); print("  FAIL  ", m)
def warn(m): WARNS.append(m); print("  warn  ", m)
def check(cond, good, bad): ok(good) if cond else fail(bad)

MH_MAGIC_64 = 0xfeedfacf; FAT_MAGIC = 0xcafebabe
CPU_TYPE_ARM64 = 0x0100000c; ARM64E_NEW_ABI = 0x80000002
LC = dict(LOAD_DYLIB=0xc, ID_DYLIB=0xd, LOAD_WEAK=0x80000018, REEXPORT=0x8000001f, RPATH=0x8000001c,
          CODE_SIG=0x1d, BUILD_VERSION=0x32, VERSION_MIN_IPHONEOS=0x25)
PLATFORM_IOS = 2
SYSTEM_PREFIXES = ("/System/Library/", "/usr/lib/")

def vtuple(v): return ((v >> 16) & 0xffff, (v >> 8) & 0xff, v & 0xff)

def parse_macho(path):
    """Returns list of slice dicts, or raises ValueError."""
    d = open(path, "rb").read()
    if len(d) < 32: raise ValueError("file too small")
    magic_be = struct.unpack(">I", d[:4])[0]
    slices = []
    if magic_be == FAT_MAGIC:
        n = struct.unpack(">I", d[4:8])[0]
        if n < 1 or n > 8: raise ValueError("bad fat arch count")
        for i in range(n):
            ct, cs, off, size, _ = struct.unpack(">IIIII", d[8+20*i:28+20*i])
            slices.append((ct, cs, off, size))
    else:
        slices.append((None, None, 0, len(d)))
    out = []
    for fat_ct, fat_cs, off, size in slices:
        if off + 32 > len(d): raise ValueError("slice outside file")
        magic, ct, cs, ft, ncmds, sizeofcmds, flags, _ = struct.unpack("<IIIIIIII", d[off:off+32])
        if magic != MH_MAGIC_64: raise ValueError("not a 64-bit little-endian Mach-O (magic 0x%x)" % magic)
        if fat_ct is not None and (fat_ct != ct or fat_cs != cs): raise ValueError("fat header disagrees with slice header")
        s = dict(cputype=ct, cpusubtype=cs, filetype=ft, deps=[], rpaths=[], idname=None, platform=None, minos=None,
                 codesig=False, data=d[off:off+size])
        p = off + 32
        for _ in range(ncmds):
            if p + 8 > len(d): raise ValueError("truncated load commands")
            cmd, cmdsize = struct.unpack("<II", d[p:p+8])
            if cmdsize < 8 or p + cmdsize > off + size: raise ValueError("bad load command size")
            if cmd in (LC["LOAD_DYLIB"], LC["LOAD_WEAK"], LC["REEXPORT"], LC["ID_DYLIB"], LC["RPATH"]):
                stroff = struct.unpack("<I", d[p+8:p+12])[0]
                name = d[p+stroff:p+cmdsize].split(b"\0")[0].decode("utf-8", "replace")
                if cmd == LC["ID_DYLIB"]: s["idname"] = name
                elif cmd == LC["RPATH"]: s["rpaths"].append(name)
                else: s["deps"].append(name)
            elif cmd == LC["BUILD_VERSION"]:
                s["platform"], s["minos"] = struct.unpack("<II", d[p+8:p+16])
            elif cmd == LC["VERSION_MIN_IPHONEOS"]:
                s["platform"], s["minos"] = PLATFORM_IOS, struct.unpack("<I", d[p+8:p+12])[0]
            elif cmd == LC["CODE_SIG"]: s["codesig"] = True
            p += cmdsize
        out.append(s)
    return out

def check_macho(path, rel, kind, need_frameworks, forbid_deps=()):
    print(f"\n[Mach-O] {rel}")
    try: slices = parse_macho(path)
    except Exception as e: fail(f"{rel}: invalid Mach-O ({e})"); return
    ok(f"{rel}: valid Mach-O structure, {len(slices)} slice(s)")
    check(len(slices) == 1, f"{rel}: single arm64e slice", f"{rel}: expected exactly one slice, found {len(slices)}")
    for s in slices:
        check(s["cputype"] == CPU_TYPE_ARM64, "cputype = ARM64", f"cputype 0x{s['cputype']:x} is not ARM64")
        check(s["cpusubtype"] == ARM64E_NEW_ABI,
              "cpusubtype = 0x80000002 (arm64e NEW ABI)",
              f"cpusubtype 0x{s['cpusubtype']:x}: NOT the arm64e new ABI (0x80000002). iOS 15+ will not load this. Build with Xcode on macOS")
        check(s["filetype"] in (6, 8), "file type is dylib/bundle", f"unexpected Mach-O filetype {s['filetype']}")
        check(s["platform"] == PLATFORM_IOS, "platform = iOS", f"platform {s['platform']} is not iOS (2)")
        if s["minos"] is None: fail("no deployment target load command")
        else:
            v = vtuple(s["minos"])
            check((14, 0, 0) <= v <= (15, 0, 0), f"deployment target {v[0]}.{v[1]} within 14.0..15.0", f"deployment target {v} outside 14.0..15.0 (Makefile requests 15.0)")
        check(s["codesig"], "LC_CODE_SIGNATURE present", "no code signature (ldid signing missing)")
        if kind == "dylib": check(bool(s["idname"]), f"LC_ID_DYLIB = {s['idname']}", "dylib has no install name")
        for dep in s["deps"]:
            good = dep.startswith(SYSTEM_PREFIXES) or dep.startswith("@loader_path/.jbroot/") or dep.startswith("@rpath/")
            if dep.startswith("@rpath/"): warn(f"{rel}: @rpath dependency {dep} (verify rpath resolves under RootHide)")
            check(good, f"dep ok: {dep}", f"{rel}: dependency '{dep}' is neither a system library nor a RootHide-relative path")
            check("/var/jb" not in dep and "/var/containers/Bundle" not in dep, "no hard-coded jailbreak root in dependency", f"{rel}: dependency hard-codes a jailbreak root: {dep}")
        for rp in s["rpaths"]: check("/var/jb" not in rp, f"rpath ok: {rp}", f"{rel}: rpath hard-codes /var/jb: {rp}")
        linked = " ".join(s["deps"])
        for fw in need_frameworks:
            check(f"/{fw}.framework/" in linked, f"links {fw}.framework", f"{rel}: required framework {fw} is not linked")
        for bad in forbid_deps: check(bad not in linked, f"does not link {bad}", f"{rel}: forbidden dependency {bad}")
        blob = s["data"]
        check(b"/var/jb" not in blob, "no '/var/jb' string (RootHide has no fixed root)", f"{rel}: contains hard-coded '/var/jb' path (rootless-only assumption)")
    return slices

def read_control(text):
    f, cur = {}, None
    for line in text.splitlines():
        if line[:1] in " \t" and cur: f[cur] += "\n" + line.strip()
        elif ":" in line: cur, v = line.split(":", 1); f[cur.strip()] = v.strip()
    return f

def extract_deb(deb, dest):
    data = open(deb, "rb").read()
    if data[:8] != b"!<arch>\n": raise ValueError("not an ar archive")
    pos, members = 8, {}
    while pos + 60 <= len(data):
        name = data[pos:pos+16].decode().strip().rstrip("/"); size = int(data[pos+48:pos+58].decode().strip())
        members[name] = data[pos+60:pos+60+size]; pos += 60 + size + (size & 1)
    ctl = next((n for n in members if n.startswith("control.tar")), None)
    dat = next((n for n in members if n.startswith("data.tar")), None)
    if not ctl or not dat: raise ValueError("deb lacks control.tar/data.tar (members: %s)" % list(members))
    for n, sub in ((ctl, "DEBIAN"), (dat, "")):
        os.makedirs(os.path.join(dest, sub), exist_ok=True)
        with tarfile.open(fileobj=io.BytesIO(members[n])) as t:
            for m in t.getmembers():
                if m.name.startswith(("/", "..")) or ".." in m.name.split("/"): raise ValueError("unsafe path in archive: " + m.name)
            t.extractall(os.path.join(dest, sub), filter="data") if sys.version_info >= (3, 12) else t.extractall(os.path.join(dest, sub))
    return members

def main():
    ap = argparse.ArgumentParser(); g = ap.add_mutually_exclusive_group(required=True)
    g.add_argument("--deb"); g.add_argument("--root")
    a = ap.parse_args()
    tmp = None
    if a.deb:
        tmp = tempfile.TemporaryDirectory(); root = tmp.name
        print(f"[package] {a.deb}")
        try: extract_deb(a.deb, root); ok("deb is a valid ar archive with control + data tarballs")
        except Exception as e: fail(f"cannot read deb: {e}"); return finish()
    else: root = a.root

    print("\n[Debian metadata]")
    cpath = os.path.join(root, "DEBIAN", "control")
    if not os.path.isfile(cpath): fail("DEBIAN/control missing"); return finish()
    c = read_control(open(cpath).read())
    for k in ("Package", "Name", "Version", "Architecture", "Description", "Maintainer", "Section", "Depends"):
        check(bool(c.get(k)), f"control {k}: {c.get(k)}", f"control field '{k}' missing/empty")
    check(c.get("Package") == "com.bootvision.tweak", "package id com.bootvision.tweak", f"unexpected Package id {c.get('Package')}")
    check(c.get("Architecture") == "iphoneos-arm64e", "Architecture iphoneos-arm64e (RootHide scheme)", f"Architecture '{c.get('Architecture')}' must be iphoneos-arm64e for this build")
    check(bool(re.match(r"^\d+(\.\d+)*([~+-][\w.~+-]+)?$", c.get("Version", ""))), "Version syntax valid", f"invalid Version '{c.get('Version')}'")
    deps = c.get("Depends", "")
    for need in ("mobilesubstrate", "preferenceloader"): check(need in deps, f"Depends includes {need}", f"Depends lacks {need}")
    check("firmware" in deps, "Depends declares minimum firmware", "Depends lacks 'firmware (>= ...)'")

    print("\n[Theos layout / RootHide path hygiene]")
    required = ["Library/MobileSubstrate/DynamicLibraries/BootVision.dylib", "Library/MobileSubstrate/DynamicLibraries/BootVision.plist",
                "Library/PreferenceBundles/BootVisionPrefs.bundle/BootVisionPrefs", "Library/PreferenceBundles/BootVisionPrefs.bundle/Info.plist",
                "Library/PreferenceBundles/BootVisionPrefs.bundle/Root.plist", "Library/PreferenceLoader/Preferences/BootVision.plist"]
    for r in required: check(os.path.isfile(os.path.join(root, r)), f"present: {r}", f"MISSING: {r}")
    allfiles = [os.path.relpath(os.path.join(dp, f), root) for dp, _, fs in os.walk(root) for f in fs]
    check(not any(f.startswith(("var/jb", "private/var/jb", "rootfs")) for f in allfiles), "no files under /var/jb (RootHide installs relative to jbroot)", "package contains /var/jb paths (rootless layout), incompatible with RootHide")
    top = sorted({f.split("/")[0] for f in allfiles}); check(set(top) <= {"DEBIAN", "Library"}, f"top-level dirs: {top}", f"unexpected top-level dirs {top}")

    print("\n[Filter plist]")
    fp = os.path.join(root, "Library/MobileSubstrate/DynamicLibraries/BootVision.plist")
    if os.path.isfile(fp):
        try:
            fd = plistlib.load(open(fp, "rb")); check(fd.get("Filter", {}).get("Bundles") == ["com.apple.springboard"], "filter = com.apple.springboard only", f"filter is {fd}")
        except Exception as e:
            # Theos may keep the old-style ASCII plist
            txt = open(fp).read(); check("com.apple.springboard" in txt and txt.count("com.") == 1, "filter = com.apple.springboard only (ASCII plist)", f"cannot confirm filter: {e}")

    check_macho(os.path.join(root, required[0]), "BootVision.dylib", "dylib", ["UIKit", "Foundation"], forbid_deps=("Preferences",))
    bundle = os.path.join(root, "Library/PreferenceBundles/BootVisionPrefs.bundle")
    # Preferences.framework is private and is already loaded by the Settings
    # process on the target jailbreak. The bundle intentionally uses dynamic
    # lookup so the macOS linker does not require an unavailable SDK copy.
    check_macho(os.path.join(bundle, "BootVisionPrefs"), "BootVisionPrefs", "bundle", ["UIKit", "Foundation", "PhotosUI"])
    warn("BootVisionPrefs: Preferences.framework is resolved at runtime by Settings (dynamic lookup)")

    print("\n[PreferenceLoader + bundle resources]")
    try:
        ent = plistlib.load(open(os.path.join(root, required[5]), "rb"))["entry"]
    except Exception:
        txt = open(os.path.join(root, required[5])).read()
        ent = {k: v.strip(' "') for k, v in re.findall(r"(\w+)\s*=\s*([^;{]+);", txt)}
    check(ent.get("bundle") == "BootVisionPrefs", "entry.bundle = BootVisionPrefs", f"entry.bundle wrong: {ent.get('bundle')}")
    check(os.path.isdir(os.path.join(root, "Library/PreferenceBundles", ent.get("bundle", "?") + ".bundle")), "entry.bundle directory exists", "entry.bundle points to a missing directory")
    icon = ent.get("icon", "")
    stem, ext = os.path.splitext(icon)
    have = [f for f in (icon, f"{stem}@2x{ext}", f"{stem}@3x{ext}") if os.path.isfile(os.path.join(bundle, f))]
    check(bool(icon) and icon in have, f"icon {icon} present (+ {[h for h in have if h != icon]})", f"entry.icon '{icon}' not found in bundle (found {have})")
    try:
        info = plistlib.load(open(os.path.join(bundle, "Info.plist"), "rb"))
        check(info.get("CFBundleExecutable") == "BootVisionPrefs" and os.path.isfile(os.path.join(bundle, "BootVisionPrefs")), "CFBundleExecutable exists", "CFBundleExecutable missing or mismatched")
        pc = info.get("NSPrincipalClass", ""); bin_ = open(os.path.join(bundle, "BootVisionPrefs"), "rb").read()
        check(pc == ent.get("detail") and pc.encode() in bin_, f"principal/detail class {pc} present in binary", f"NSPrincipalClass/detail '{pc}' vs '{ent.get('detail')}' not found in binary")
    except Exception as e: fail(f"Info.plist unreadable: {e}")
    try:
        rp = plistlib.load(open(os.path.join(bundle, "Root.plist"), "rb"))
        labels = {i["label"] for i in rp["items"] if "label" in i}; ok(f"Root.plist parses ({len(rp['items'])} items)")
        for lang in ("en", "vi"):
            sp = os.path.join(bundle, f"{lang}.lproj", "BVLocalizable.strings")
            if not os.path.isfile(sp): fail(f"missing {lang}.lproj/BVLocalizable.strings"); continue
            names = set(re.findall(r'^"(.*?)" =', open(sp, encoding="utf-8").read(), re.M))
            miss = sorted(l for l in labels if l not in names)
            check(not miss, f"{lang}: every Root.plist label localized", f"{lang}: unlocalized labels {miss[:5]}")
        for i in rp["items"]:
            if i.get("action"): check(i["action"].encode() in bin_, f"action '{i['action']}' implemented in binary", f"Root.plist action '{i['action']}' not found in binary")
            if i.get("get"): check(i["get"].split(":")[0].encode() in bin_, f"getter '{i['get']}' implemented", f"getter '{i['get']}' not found in binary")
    except Exception as e: fail(f"Root.plist check failed: {e}")
    return finish()

def finish():
    print(f"\n== {len(OKS)} ok, {len(WARNS)} warnings, {len(FAILS)} FAILED ==")
    for f in FAILS: print("  FAIL:", f)
    return 1 if FAILS else 0

if __name__ == "__main__": sys.exit(main())
