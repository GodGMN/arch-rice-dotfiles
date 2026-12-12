#!/usr/bin/env python3
"""Undo one install. Preserve post-install edits under .dotfiles-backup too."""
import argparse
import os
import shutil
import tempfile
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("backup", type=Path, help="directory printed by install.sh")
    parser.add_argument("--yes", action="store_true", help="apply the preview")
    args = parser.parse_args()
    home = Path.home()
    base = home / ".dotfiles-backup"
    backup = args.backup.absolute()
    receipt = backup / ".files"
    if (backup.parent != base or base.is_symlink() or backup.is_symlink()
            or receipt.is_symlink() or not receipt.is_file()):
        parser.error("pass an installation backup directory under ~/.dotfiles-backup")
    if os.geteuid() == 0:
        parser.error("run as the desktop user, without sudo")
    if (backup / ".restored").exists():
        parser.error("this installation was already restored")

    changes = []
    for line in receipt.read_text().splitlines():
        if line.endswith("/"):
            continue
        rel = Path(line)
        if (len(rel.parts) < 2 or rel.is_absolute() or ".." in rel.parts
                or rel.parts[0] not in {".config", ".local", "Pictures"}):
            parser.error(f"unexpected receipt entry: {line}")
        for root in (home, backup):
            if any((root / p).is_symlink() for p in rel.parents):
                parser.error(f"refusing to follow a directory link under {root}: {line}")
            path = root / rel
            if path.exists() and not (path.is_symlink() or path.is_file()):
                parser.error(f"expected a file or link: {path}")
        original = backup / rel
        if original.is_symlink() or original.is_file():
            print(f"Restore original  {rel}")
        elif (home / rel).is_symlink() or (home / rel).is_file():
            print(f"Move aside        {rel}")
        else:
            continue
        changes.append(rel)

    if not args.yes:
        print("Preview only. Review the paths and rerun with --yes to apply.")
        return
    saved = Path(tempfile.mkdtemp(dir=base, prefix="saved-"))
    print(f"Keeping the current files, including your edits, in {saved}", flush=True)
    for rel in changes:
        dest, original = home / rel, backup / rel
        if dest.is_symlink() or dest.exists():
            (saved / rel).parent.mkdir(parents=True, exist_ok=True)
            shutil.move(dest, saved / rel)
        if original.is_symlink() or original.exists():
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(original, dest, follow_symlinks=False)
    (backup / ".restored").write_text(f"{saved}\n")
    print("Restored. Log out and back in to load your previous desktop.")


if __name__ == "__main__":
    main()
