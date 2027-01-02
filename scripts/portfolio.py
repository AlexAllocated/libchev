"""Build the evergreen catalog from approved, existing game reels and stills.

Run from the LibChev checkout. Inputs are sibling working copies, never network
downloads. Re-run after an approved reel changes, then review the inventories.
"""
from pathlib import Path
import argparse
import hashlib
import json
import tempfile
import subprocess

ROOT = Path(__file__).resolve().parents[2]
QT, CB, NP = (ROOT / name for name in ('QuestTogether', 'chocolatebars', 'NoPoizen'))
MEDIA = QT / 'Media/LoginAnnouncements'


def vial_icon():
    # The vector master already exposes a standalone symbol. Only export that
    # element so the background and lettering never enter the small icon.
    png = subprocess.check_output([
        'rsvg-convert', '--export-id', 'poison-vial', '--height', '240',
        '--page-width', '256', '--page-height', '256', '--left', '37', '--top', '8',
        NP/'logo.svg',
    ])
    return subprocess.check_output([
        'magick', 'png:-', '-type', 'TrueColorAlpha', '-depth', '8',
        '-compress', 'none', 'tga:-',
    ], input=png)


def portable_chocolate():
    """Pack the English assets and one mix into a lazy data-only reel."""
    with tempfile.TemporaryDirectory() as temp:
        manifest = Path(temp) / 'media.txt'
        code = subprocess.check_output(['lua5.1', Path(__file__).with_name('export_portfolio.lua'), QT, manifest])
        files = manifest.read_text().splitlines()
        return code, {f'BarFilm/{p}': (MEDIA/p).read_bytes() for p in files}


def install(host, assets, cbcode, bar):
    checker = Path(__file__).with_name("portfolio_media.py")
    (host/"scripts"/checker.name).write_bytes(checker.read_bytes())
    data = dict(assets)
    if host != QT:
        (host/'ChocolateBarsFilmData.lua').write_bytes(cbcode)
        data.update(bar)
    if host != CB:
        (host/'QuestTogetherFilmData.lua').write_bytes((CB/'QuestTogetherFilmData.lua').read_bytes())
        clips = ['Master.ogg']+[f'Join{i}.ogg' for i in range(1,91)]+[f'Scene{i}.blp' for i in range(1,7)]
        for clip in clips:
            data['QuestFilm/'+clip]=(CB/'Media/QuestTogether'/clip).read_bytes()
    path = host/'Media/Portfolio'
    for rel, buf in data.items():
        file = path/rel
        file.parent.mkdir(parents=True,exist_ok=True)
        file.write_bytes(buf)
    inventory = {k:hashlib.sha256(v).hexdigest() for k,v in data.items()}
    (path/'files.json').write_text(json.dumps(inventory,sort_keys=True,indent=2)+'\n')
    print(host.name,len(data),sum(map(len,data.values())),'bytes')


def still(path, seconds):
    return subprocess.check_output(['ffmpeg','-nostdin','-loglevel','error','-ss',str(seconds),'-i',str(path),
        '-frames:v','1','-vf','scale=512:256:flags=lanczos,format=bgr24','-c:v','targa','-rle','0','-f','image2pipe','-'])


if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--quest-master',type=Path,required=True)
    args=parser.parse_args()
    assets={'QuestPoster.tga':still(args.quest_master,12.5),
            'BarPoster.tga':still(CB/'docs/gallery/ChocolateBars-Commercial.mp4',7.5),
            'QuestTogether.tga':(QT/'Media/QuestTogetherIcon.tga').read_bytes(),
            'chocolatebars.tga':(QT/'Media/ChocolateBarsIcon.tga').read_bytes(),
            'NoPoizen.tga':vial_icon()}
    code,bar = portable_chocolate()
    for host in (QT,CB,NP):
        install(host,assets,code,bar)
