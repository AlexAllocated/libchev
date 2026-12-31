"""Rebuild the shared video controls from the original vector master."""
from io import BytesIO
from pathlib import Path
from struct import pack
import subprocess

from PIL import Image


def build():
    src = Path(__file__).with_name("VideoChrome.svg")
    png = subprocess.check_output(["rsvg-convert", "-w", "1024", "-h", "1024", str(src)])
    buffer = BytesIO()
    with Image.open(BytesIO(png)) as image:
        image.convert("RGBA").save(buffer, format="DDS", pixel_format="DXT5")
    dds = buffer.getvalue()
    pixels = dds[128:]
    assert dds[84:88] == b"DXT5" and len(pixels) == 1024 ** 2
    header = pack("<4sI4BII", b"BLP2", 1, 2, 8, 7, 0, 1024, 1024)
    return header + pack("<16I", 1172, *([0] * 15)) + pack("<16I", len(pixels), *([0] * 15)) + bytes(1024) + pixels


if __name__ == "__main__":
    (Path(__file__).resolve().parents[1] / "VideoChrome.blp").write_bytes(build())
