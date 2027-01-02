"""Verify the evergreen portfolio separately from patch-note releases."""
import hashlib
import json
import re


def portfolio_files(read):
    root = "Media/Portfolio/"
    inventory = json.loads(read(root + "files.json"))
    if not {"QuestPoster.tga", "BarPoster.tga", "NoPoizen.tga", "QuestTogether.tga",
            "chocolatebars.tga"} <= inventory.keys():
        raise ValueError("Incomplete portfolio artwork")
    paths = []
    for name, digest in inventory.items():
        if not re.fullmatch(r"(?:[a-zA-Z0-9]+/)*[a-zA-Z0-9-]+\.(?:tga|blp|ogg)", name):
            raise ValueError("Invalid portfolio media path")
        path = root + name
        if hashlib.sha256(read(path)).hexdigest() != digest:
            raise ValueError("Portfolio asset mismatch: " + path)
        paths.append(path)
    return [root + 'files.json', *paths]
