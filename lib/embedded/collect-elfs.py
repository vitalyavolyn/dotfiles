import json
import os
import shutil
import subprocess
import sys


def is_elf(path):
    if os.path.islink(path) or not os.path.isfile(path):
        return False
    with open(path, "rb") as f:
        return f.read(4) == b"\x7fELF"


def patchelf(*args):
    return subprocess.run(["patchelf", *args], capture_output=True, text=True)


def verify(root, extra_lib_dirs):
    search_dirs = ["lib", "usr/lib", *extra_lib_dirs]
    avail = set()
    for d in search_dirs:
        full = os.path.join(root, d.lstrip("/"))
        if os.path.isdir(full):
            avail.update(os.listdir(full))

    missing = []
    for cur, _, files in os.walk(root):
        for fn in files:
            if fn.endswith(".ko"):
                continue
            fp = os.path.join(cur, fn)
            if not is_elf(fp):
                continue
            needed = patchelf("--print-needed", fp)
            if needed.returncode != 0:
                continue
            for soname in (s.strip() for s in needed.stdout.splitlines() if s.strip()):
                if soname not in avail:
                    missing.append((os.path.relpath(fp, root), soname))

    if missing:
        for rel, soname in sorted(missing):
            print(f"unresolved DT_NEEDED: {rel} -> {soname}", file=sys.stderr)
        sys.exit(1)


def main():
    if sys.argv[1] == "--verify":
        verify(sys.argv[2], sys.argv[3:])
        return

    root, strip_bin, manifest_path = sys.argv[1:4]
    entries = json.load(open(manifest_path))
    lib_dir = os.path.join(root, "lib")
    os.makedirs(lib_dir, exist_ok=True)

    queue = []
    copied_bins = []

    for entry in entries:
        src = entry["src"]
        dst = os.path.join(root, entry["dst"])
        if os.path.isdir(src):
            os.makedirs(dst, exist_ok=True)
            for fn in os.listdir(src):
                s = os.path.join(src, fn)
                if not os.path.isfile(s):
                    continue
                d = os.path.join(dst, fn)
                shutil.copy2(os.path.realpath(s), d)
                os.chmod(d, 0o755)
                queue.append(s)
                copied_bins.append(d)
        else:
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copy2(os.path.realpath(src), dst)
            os.chmod(dst, 0o755)
            queue.append(src)
            copied_bins.append(dst)

    seen = set()
    copied_libs = []
    while queue:
        real = os.path.realpath(queue.pop(0))
        if real in seen or not is_elf(real):
            continue
        seen.add(real)

        needed = patchelf("--print-needed", real)
        if needed.returncode != 0:
            continue
        rpaths = [
            p
            for p in patchelf("--print-rpath", real).stdout.strip().split(":")
            if p and os.path.isdir(p)
        ]

        for soname in (s.strip() for s in needed.stdout.splitlines() if s.strip()):
            if soname.startswith("ld-"):
                continue
            dst = os.path.join(lib_dir, soname)
            if os.path.exists(dst):
                continue
            for rp in rpaths:
                cand = os.path.join(rp, soname)
                if os.path.exists(cand):
                    shutil.copy2(os.path.realpath(cand), dst)
                    os.chmod(dst, 0o755)
                    queue.append(cand)
                    copied_libs.append(dst)
                    break

    for p in copied_bins:
        if not is_elf(p):
            continue
        if patchelf("--print-interpreter", p).returncode == 0:
            patchelf(
                "--set-interpreter",
                "/lib/ld-linux-armhf.so.3",
                "--set-rpath",
                "/lib:/usr/lib",
                p,
            )
        subprocess.run([strip_bin, "--strip-unneeded", p], capture_output=True)

    for p in copied_libs:
        if os.path.basename(p).startswith("ld-") or not is_elf(p):
            continue
        patchelf("--set-rpath", "/lib:/usr/lib", p)
        subprocess.run([strip_bin, "--strip-unneeded", p], capture_output=True)

    for fn in os.listdir(lib_dir):
        if fn.startswith("ld-"):
            continue
        p = os.path.join(lib_dir, fn)
        if p in copied_libs or not is_elf(p):
            continue
        patchelf("--set-rpath", "/lib:/usr/lib", p)
        subprocess.run([strip_bin, "--strip-unneeded", p], capture_output=True)


if __name__ == "__main__":
    main()
