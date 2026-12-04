"""Copy new and changed golden PNGs of the mobile app into a staging directory.

Run from the repository root after `flutter test --update-goldens`. Candidates are the untracked
or modified files matching apps/mobile/test/**/goldens/*.png; ignored paths (test/zz_preview/,
test/**/failures/) and deleted files are skipped. Each file is copied with its path relative to
apps/mobile/, so the staging directory can be unpacked onto apps/mobile/. Prints one path per
line and exits 0, also when nothing changed (the target then stays empty). Used by goldens.yml.
"""
from pathlib import Path
import shutil
import subprocess
import sys

APP = Path("apps/mobile")
PATHSPEC = ":(glob)apps/mobile/test/**/goldens/*.png"


def changed_goldens(root):
    """Paths (relative to root) of new or modified goldens that still exist."""
    listed = subprocess.run(
        ["git", "ls-files", "-z", "--modified", "--others", "--exclude-standard", "--", PATHSPEC],
        cwd=root, check=True, capture_output=True,
    ).stdout.decode()
    paths = sorted({Path(entry) for entry in listed.split("\0") if entry})
    return [path for path in paths if (root / path).is_file()]


def stage(root, target):
    """Copy the changed goldens below target, keeping their path relative to apps/mobile/."""
    staged = []
    for path in changed_goldens(root):
        relative = path.relative_to(APP)
        destination = target / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(root / path, destination)
        staged.append(relative.as_posix())
    return staged


def main(argv=None, root=None):
    args = sys.argv[1:] if argv is None else argv
    if len(args) != 1:
        print("usage: stage_changed_goldens.py <target-dir>", file=sys.stderr)
        return 2
    target = Path(args[0])
    target.mkdir(parents=True, exist_ok=True)
    for path in stage(Path.cwd() if root is None else root, target):
        print(path)
    return 0


if __name__ == "__main__":
    sys.exit(main())
