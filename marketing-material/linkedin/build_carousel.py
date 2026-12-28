"""Turns a carousel HTML file into the PDF that LinkedIn takes under "Add a document".

Usage: python build_carousel.py wifi-tray/linkedin-carousel-source.html
Needs Windows with Microsoft Edge, and Pillow (pip install pillow).
Each <section> in the HTML must be one slide of exactly 1080 x 1350.
"""
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

from PIL import Image

EDGE = r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
WIDTH, HEIGHT, SCALE = 1080, 1350, 2


def take_picture(page, shot, profile, seconds=12):
    # Edge sometimes saves the picture and never closes, or closes before saving.
    # So wait for the picture itself, then close the Edge started here.
    # Output is discarded, not captured: Edge's helper processes hold a captured pipe open.
    edge = subprocess.Popen([
        EDGE, "--headless", "--disable-gpu", "--hide-scrollbars",
        f"--user-data-dir={profile}", f"--window-size={WIDTH},{HEIGHT}",
        f"--force-device-scale-factor={SCALE}", f"--screenshot={shot}", page.as_uri(),
    ], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        for _ in range(seconds * 4):
            try:
                with Image.open(shot) as image:
                    return image.convert("RGB")
            except OSError:
                time.sleep(0.25)
        return None
    finally:
        edge.kill()


def remove_folder(folder):
    # Edge can keep its profile files open for a few seconds after it exits.
    for _ in range(20):
        shutil.rmtree(folder, ignore_errors=True)
        if not folder.exists():
            return
        time.sleep(0.5)
    print(f"Please delete {folder} by hand: Edge still has it open.")


def render_slide(html, number, source, folder):
    # One slide at a time: a single picture of all slides can run a busy PC out of memory.
    # <base> must come first, or fonts named in the page's own <style> are looked up in the wrong folder.
    base = f'<head><base href="{source.parent.as_uri()}/">'
    only = f"<style>section{{display:none}}section:nth-of-type({number}){{display:block}}</style></head>"
    page = folder / f"slide{number}.html"
    page.write_text(html.replace("<head>", base, 1).replace("</head>", only, 1), encoding="utf-8")
    shot = folder / f"slide{number}.png"
    # A new profile for each try, so a stuck Edge cannot block the next one.
    for attempt in (1, 2):
        image = take_picture(page, shot, folder / f"profile{number}-{attempt}")
        if image:
            break
    else:
        sys.exit("Edge did not produce a picture. The PC may be low on memory: close some programs and try again.")
    if image.size != (WIDTH * SCALE, HEIGHT * SCALE):
        sys.exit(f"Slide {number} came out as {image.size}, expected {(WIDTH * SCALE, HEIGHT * SCALE)}")
    return image


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    source = Path(sys.argv[1]).resolve()
    html = source.read_text(encoding="utf-8")
    count = len(re.findall(r"<section\b", html))
    if count == 0 or "<head>" not in html or "</head>" not in html:
        sys.exit(f"No slides found in {source}")

    # Not the system temp folder: the Microsoft Store version of Python keeps that private,
    # so Edge could not save its pictures there.
    folder = Path(tempfile.mkdtemp(prefix=".build-", dir=source.parent))
    try:
        slides = [render_slide(html, n, source, folder) for n in range(1, count + 1)]
    finally:
        remove_folder(folder)

    target = source.with_name("linkedin-carousel.pdf")
    slides[0].save(target, save_all=True, append_images=slides[1:], resolution=72 * SCALE, quality=93)
    print(f"{target.name}: {count} slides")


if __name__ == "__main__":
    main()
