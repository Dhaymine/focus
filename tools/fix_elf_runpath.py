#!/usr/bin/env python3
"""Remove build-machine paths from the RUNPATH/RPATH of a Flutter Linux bundle.

Flutter plugin libraries are linked against libflutter_linux_gtk.so inside the
build tree, so they are shipped with RUNPATH=<checkout>/linux/flutter/ephemeral.
That path does not exist on a user's machine, and namcap rejects it ("Insecure
RUNPATH"). Every entry is dropped unless it is relative to the file itself
($ORIGIN...) or inside /usr/lib. A file left without any entry gets the one it
needs:  lib/*.so -> $ORIGIN   (libflutter_linux_gtk.so sits next to the plugins)
        <root>/focus -> $ORIGIN/lib

The string is rewritten in place inside .dynstr (the new value is always
shorter than the old one), so nothing moves and no tool besides Python is
needed. Anything this cannot do safely is an error, never a silent skip.

usage: fix_elf_runpath.py <bundle-dir>
"""
import os
import struct
import sys

DT_NULL, DT_RPATH, DT_RUNPATH = 0, 15, 29
DT_STRING_TAGS = {1, 14, 15, 29, 19, 0x7FFFFFFD, 0x7FFFFFFF}  # NEEDED SONAME RPATH RUNPATH ...
SHT_DYNAMIC, SHT_DYNSYM = 6, 11


def allowed(entry: str) -> bool:
    return entry.startswith(("$ORIGIN", "${ORIGIN}", "/usr/lib"))


def sections(data):
    shoff, = struct.unpack_from("<Q", data, 0x28)
    shentsize, shnum = struct.unpack_from("<HH", data, 0x3A)
    if shoff == 0 or shnum == 0:
        raise ValueError("no section headers (stripped with sstrip?)")
    out = []
    for i in range(shnum):
        (name, typ, flags, addr, off, size, link, info, align,
         entsize) = struct.unpack_from("<IIQQQQIIQQ", data, shoff + i * shentsize)
        out.append(dict(type=typ, off=off, size=size, link=link, entsize=entsize))
    return out


def cstr(data, pos):
    end = data.index(b"\0", pos)
    return data[pos:end].decode("utf-8", "surrogateescape"), end - pos


def fix_file(path, default):
    """Returns True when the file was changed."""
    with open(path, "rb") as fh:
        data = bytearray(fh.read())
    if data[:4] != b"\x7fELF":
        return False
    if data[4] != 2 or data[5] != 1:
        raise ValueError("only little-endian ELF64 is supported")

    secs = sections(data)
    dyn = next((s for s in secs if s["type"] == SHT_DYNAMIC), None)
    if dyn is None:
        return False
    strtab = secs[dyn["link"]]

    entries = []
    for pos in range(dyn["off"], dyn["off"] + dyn["size"], 16):
        tag, val = struct.unpack_from("<qQ", data, pos)
        if tag == DT_NULL:
            break
        entries.append((tag, val))

    changed = False
    for tag, val in entries:
        if tag not in (DT_RPATH, DT_RUNPATH):
            continue
        start = strtab["off"] + val
        old, length = cstr(data, start)
        keep = [e for e in old.split(":") if e and allowed(e)]
        new = ":".join(keep) or default
        if new == old:
            continue
        nb, ob = new.encode(), old.encode("utf-8", "surrogateescape")
        if len(nb) > len(ob):
            raise ValueError(f"cannot shrink RUNPATH {old!r} to {new!r} in place")
        # Another string must not share the tail of the one being overwritten.
        lo, hi = val + 1, val + length + 1
        for t, v in entries:
            if t in DT_STRING_TAGS and (t, v) != (tag, val) and lo <= v < hi:
                raise ValueError("dynamic string shares storage with the RUNPATH")
        for s in secs:
            if s["type"] == SHT_DYNSYM and s["link"] < len(secs) and secs[s["link"]] is strtab:
                for p in range(s["off"], s["off"] + s["size"], s["entsize"] or 24):
                    n, = struct.unpack_from("<I", data, p)
                    if lo <= n < hi:
                        raise ValueError("a symbol name shares storage with the RUNPATH")
        data[start:start + length + 1] = nb + b"\0" * (length + 1 - len(nb))
        print(f"  {os.path.relpath(path, ROOT)}: {old!r} -> {new!r}")
        changed = True

    if changed:
        with open(path, "wb") as fh:  # same inode, same mode
            fh.write(data)
    return changed


if __name__ == "__main__":
    if len(sys.argv) != 2 or not os.path.isdir(sys.argv[1]):
        sys.exit(__doc__)
    ROOT = os.path.abspath(sys.argv[1])
    count = 0
    for dirpath, _, files in os.walk(ROOT):
        for name in sorted(files):
            path = os.path.join(dirpath, name)
            if os.path.islink(path) or not os.path.isfile(path):
                continue
            rel = os.path.relpath(dirpath, ROOT)
            default = "$ORIGIN/lib" if rel == "." else "$ORIGIN"
            try:
                count += fix_file(path, default)
            except ValueError as e:
                sys.exit(f"error: {os.path.relpath(path, ROOT)}: {e}")
    print(f"RUNPATH cleaned in {count} file(s)")
