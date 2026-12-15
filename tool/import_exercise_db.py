#!/usr/bin/env python3
"""Bundle free-exercise-db (github.com/yuhonas/free-exercise-db) into the app.

Run once from the project root; the output is committed with the app so the
library works fully offline:

    python3 tool/import_exercise_db.py [--cache DIR]

* Downloads the dataset at a PINNED commit (reproducible), into a cache dir on
  the HDD (the SSD is nearly full).
* Resizes every image to 600 px wide JPEG (quality 62) → about 43 MB total
  (sharp enough to view full screen).
* Writes everything FLAT into assets/exercise_db/ — Flutter asset folders are
  not recursive, so one folder means one pubspec line:
      exercises.json          trimmed dataset, image paths rewritten
      img/<id>_<n>.jpg        resized images
      LICENSE.txt             the dataset's Unlicense + attribution

Licence (verified 2026-10-02): LICENSE.md in both free-exercise-db and its
upstream wrkout/exercises.json is The Unlicense (public domain).
"""

import argparse
import io
import json
import shutil
import tarfile
import urllib.request
from pathlib import Path

from PIL import Image

REPO = "yuhonas/free-exercise-db"
COMMIT = "f00c92c7dcf1216a928a52c3706c7ce8e2f71ed5"  # main @ 2026-09-27
TARBALL = f"https://codeload.github.com/{REPO}/tar.gz/{COMMIT}"

IMAGE_WIDTH = 600
JPEG_QUALITY = 62

KEEP_FIELDS = [
    "id", "name", "force", "level", "mechanic", "equipment",
    "primaryMuscles", "secondaryMuscles", "instructions", "category",
]

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "exercise_db"


def download(cache: Path) -> Path:
    cache.mkdir(parents=True, exist_ok=True)
    archive = cache / f"free-exercise-db-{COMMIT}.tar.gz"
    if not archive.exists():
        print(f"Downloading {TARBALL} …")
        tmp = archive.with_suffix(".part")
        with urllib.request.urlopen(TARBALL) as resp, open(tmp, "wb") as f:
            shutil.copyfileobj(resp, f)
        tmp.rename(archive)
    return archive


def resize(data: bytes) -> bytes:
    img = Image.open(io.BytesIO(data)).convert("RGB")
    if img.width > IMAGE_WIDTH:
        height = round(img.height * IMAGE_WIDTH / img.width)
        img = img.resize((IMAGE_WIDTH, height), Image.LANCZOS)
    out = io.BytesIO()
    img.save(out, "JPEG", quality=JPEG_QUALITY, optimize=True, progressive=True)
    return out.getvalue()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--cache", type=Path,
        default=Path("/media/shawn/DATA/dev/cache/free-exercise-db"),
        help="where the downloaded tarball is kept (default: on the HDD)")
    args = parser.parse_args()

    archive = download(args.cache)
    prefix = f"free-exercise-db-{COMMIT}/"

    if OUT.exists():
        shutil.rmtree(OUT)
    (OUT / "img").mkdir(parents=True)

    with tarfile.open(archive) as tar:
        members = {m.name: m for m in tar.getmembers() if m.isfile()}

        def read(path: str) -> bytes:
            return tar.extractfile(members[prefix + path]).read()

        exercises = json.loads(read("dist/exercises.json"))
        licence = read("LICENSE.md").decode()

        trimmed, total_bytes = [], 0
        for ex in exercises:
            images = []
            for n, src in enumerate(ex.get("images") or []):
                name = f"{ex['id']}_{n}.jpg"
                data = resize(read(f"exercises/{src}"))
                (OUT / "img" / name).write_bytes(data)
                total_bytes += len(data)
                images.append(name)
            row = {k: ex.get(k) for k in KEEP_FIELDS}
            row["images"] = images
            trimmed.append(row)

    trimmed.sort(key=lambda e: e["name"].lower())
    (OUT / "exercises.json").write_text(
        json.dumps(trimmed, ensure_ascii=False, separators=(",", ":")))
    (OUT / "LICENSE.txt").write_text(
        f"Exercise data and images: free-exercise-db by yuhonas\n"
        f"https://github.com/{REPO} (commit {COMMIT})\n"
        f"Derived from https://github.com/wrkout/exercises.json\n"
        f"Images resized to {IMAGE_WIDTH}px for bundling.\n\n{licence}")

    print(f"{len(trimmed)} exercises, "
          f"{sum(len(e['images']) for e in trimmed)} images, "
          f"{total_bytes / 1e6:.1f} MB of images → {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
