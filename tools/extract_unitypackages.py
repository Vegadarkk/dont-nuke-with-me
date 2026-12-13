"""Extract .unitypackage archives straight into a Unity project's Assets folder.

Usage: python extract_unitypackages.py <unity_project_dir> <list_file_or_dir> [more...]
A .unitypackage is a gzipped tar of <guid>/{asset,asset.meta,pathname}. Only paths under
Assets/ are written; existing files are left untouched. Prints one line per package.
"""
import os
import sys
import tarfile


def packages(args):
    for a in args:
        if os.path.isdir(a):
            for root, _, files in os.walk(a):
                for f in files:
                    if f.endswith(".unitypackage"):
                        yield os.path.join(root, f)
        elif a.endswith(".unitypackage"):
            yield a


def extract(pkg, project):
    entries = {}
    with tarfile.open(pkg, "r:gz") as tar:
        for m in tar:
            parts = m.name.replace("\\", "/").lstrip("./").split("/")
            if len(parts) != 2 or not m.isfile():
                continue
            guid, kind = parts
            d = entries.setdefault(guid, {})
            if kind == "pathname":
                d["path"] = tar.extractfile(m).read().decode("utf-8").splitlines()[0].strip()
            elif kind in ("asset", "asset.meta"):
                d[kind] = tar.extractfile(m).read()
    written = skipped = 0
    for d in entries.values():
        rel = d.get("path")
        if not rel or not rel.startswith("Assets/") or ".." in rel.split("/"):
            skipped += 1
            continue
        dst = os.path.join(project, *rel.split("/"))
        if "asset" in d:
            if os.path.exists(dst):
                skipped += 1
                continue
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            with open(dst, "wb") as f:
                f.write(d["asset"])
            written += 1
        else:
            os.makedirs(dst, exist_ok=True)
        if "asset.meta" in d and not os.path.exists(dst + ".meta"):
            with open(dst + ".meta", "wb") as f:
                f.write(d["asset.meta"])
    return written, skipped


def main():
    project = sys.argv[1]
    for pkg in packages(sys.argv[2:]):
        try:
            w, s = extract(pkg, project)
            print(f"ok {w:6d} files ({s} skipped)  {os.path.basename(pkg)}", flush=True)
        except Exception as e:  # keep going on a corrupt archive
            print(f"FAIL {os.path.basename(pkg)}: {e}", flush=True)


if __name__ == "__main__":
    main()
