"""Builds what the players get: the exe, a readme and the licences, and all of it in a zip.

    python tools/release.py

They go beside this project: the folder is ../Game, the zip ../MiceByMoonlight.zip. Close the game first.
Needs Godot's export templates (Editor > Manage Export Templates).
"""

import subprocess
import sys
import zipfile
from pathlib import Path

GODOT = r"C:\Program Files\Godot\Godot.exe"
PROJECT = Path(__file__).resolve().parent.parent
FOLDER = PROJECT.parent / "Game"
ZIP = PROJECT.parent / "MiceByMoonlight.zip"
NAME_IN_ZIP = "Mice by Moonlight"
FILES = ("MiceByMoonlight.exe", "README.txt", "LICENSES.txt")


def godot(*arguments):
    run = subprocess.run([GODOT, "--headless", "--path", str(PROJECT), *arguments],
                         capture_output=True, text=True, encoding="utf-8", errors="replace")
    if run.returncode:
        sys.exit(run.stdout + run.stderr)


def main():
    FOLDER.mkdir(exist_ok=True)
    for name in FILES:
        (FOLDER / name).unlink(missing_ok=True)
    godot("--export-release", "Windows", str(FOLDER / "MiceByMoonlight.exe"))
    godot("--script", "tools/licenses.gd", "--", str(FOLDER / "LICENSES.txt"))
    # Notepad of older Windows versions wants the mark at the start and CRLF.
    readme = (PROJECT / "release" / "README.txt").read_text(encoding="utf-8")
    (FOLDER / "README.txt").write_text(readme, encoding="utf-8-sig", newline="\r\n")
    for name in FILES:
        if not (FOLDER / name).exists():
            sys.exit(f"{name} was not made")
    with zipfile.ZipFile(ZIP, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for name in FILES:
            archive.write(FOLDER / name, f"{NAME_IN_ZIP}/{name}")
    print(f"{ZIP} ({ZIP.stat().st_size / 1e6:.0f} MB)")


if __name__ == "__main__":
    main()
