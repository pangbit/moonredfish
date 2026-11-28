"""Compare an already-built MoonRedfish ZIP with the source at a Git commit."""

import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re
import stat
import subprocess
import sys
import zipfile


ROOT = Path(__file__).resolve().parents[2]
# Reviewed ZIP from ffd6ef1: count and SHA-256 of sorted UTF-8 member names, each followed by NUL.
REVIEWED_MEMBERS = {
    "0.2.0": (958, "038a28fdcf1edc52dfec0644f4c4bd991c3e9c278f7af86eb423a0031349f180"),
}


def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args])


def module_version(commit):
    manifest = git("show", f"{commit}:moon.mod").decode("utf-8")
    version = re.search(r'^version\s*=\s*"([^"]+)"\s*$', manifest, re.MULTILINE)
    if not version:
        raise ValueError("no module version in the selected commit")
    return version.group(1)


def source_members(commit):
    members = {}
    for item in git("ls-tree", "-rz", "--full-tree", commit).split(b"\0"):
        if not item:
            continue
        meta, path = item.split(b"\t", 1)
        name = path.decode("utf-8")
        # These tracked CI and Git files are outside the distributed module.
        if name == ".gitignore" or name.startswith(".github/"):
            continue
        mode, kind, oid = meta.decode("ascii").split()
        if name == "README.md" and mode == "120000":
            if git("cat-file", "blob", oid) != b"README.mbt.md":
                raise ValueError("unexpected README.md symlink target")
            members[name] = git("rev-parse", f"{commit}:README.mbt.md").decode("ascii").strip()
        elif kind == "blob" and mode in ("100644", "100755"):
            members[name] = oid
        else:
            raise ValueError(f"unexpected source entry type: {name}")
    return members


def source_bytes(members):
    with subprocess.Popen(["git", "-C", str(ROOT), "cat-file", "--batch"],
                          stdin=subprocess.PIPE, stdout=subprocess.PIPE) as process:
        try:
            for name, oid in sorted(members.items()):
                process.stdin.write(oid.encode("ascii") + b"\n")
                process.stdin.flush()
                actual_oid, kind, size = process.stdout.readline().split()
                if actual_oid.decode("ascii") != oid or kind != b"blob":
                    raise ValueError(f"unexpected Git object for {name}")
                contents = process.stdout.read(int(size))
                if len(contents) != int(size) or process.stdout.read(1) != b"\n":
                    raise ValueError(f"incomplete Git blob for {name}")
                yield name, contents
        finally:
            process.stdin.close()
        if process.wait() != 0:
            raise ValueError("git cat-file failed")


def check_member_names(entries, members, version):
    counts = Counter(entry.filename for entry in entries)
    missing = members.keys() - counts.keys()
    extra = counts.keys() - members.keys()
    duplicates = len(entries) - len(counts)
    if missing or extra or duplicates:
        raise ValueError(f"member set mismatch: {len(extra)} extra, {len(missing)} missing, {duplicates} duplicates")

    names = b"".join(name.encode("utf-8") + b"\0" for name in sorted(counts))
    digest = hashlib.sha256(names).hexdigest()
    baseline = REVIEWED_MEMBERS.get(version)
    if baseline is not None and (len(counts), digest) != baseline:
        raise ValueError(f"member set differs from the reviewed {version} release baseline")
    return digest


def check(rev, archive):
    commit = git("rev-parse", "--verify", rev + "^{commit}").decode("ascii").strip()
    version = module_version(commit)
    if archive is None:
        archive = ROOT / "_build" / "publish" / f"pangbit-moonredfish-{version}.zip"
    members = source_members(commit)
    with zipfile.ZipFile(archive) as package:
        entries = package.infolist()
        digest = check_member_names(entries, members, version)
        for entry in entries:
            mode = entry.external_attr >> 16
            if entry.is_dir() or (entry.create_system == 3 and stat.S_IFMT(mode) not in (0, stat.S_IFREG)):
                raise ValueError(f"unexpected archive entry type: {entry.filename}")
        changed = [name for name, expected in source_bytes(members) if package.read(name) != expected]
    return {
        "commit": commit,
        "version": version,
        "release_member_baseline": "matched" if version in REVIEWED_MEMBERS else "not configured",
        "zip_sha256": hashlib.sha256(archive.read_bytes()).hexdigest(),
        "member_names_sha256": digest,
        "members": len(members),
        "matching_file_contents": len(members) - len(changed),
        "content_mismatches": changed,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path, nargs="?", help="defaults to the package for the selected version")
    parser.add_argument("--rev", default="HEAD")
    args = parser.parse_args()
    try:
        result = check(args.rev, args.archive)
    except (ValueError, OSError, zipfile.BadZipFile, subprocess.CalledProcessError) as exc:
        print(f"package check failed: {exc}", file=sys.stderr)
        return 1
    print(json.dumps(result, indent=2))
    return int(bool(result["content_mismatches"]))


if __name__ == "__main__":
    sys.exit(main())
