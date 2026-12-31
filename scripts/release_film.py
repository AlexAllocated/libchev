#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""LibChev short films. Preview locally, promote only the reviewed bytes, verify offline."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import uuid

ROOT = Path(__file__).resolve().parents[1]
PLAYER = "Libs/libchev/ReleaseFilm.lua"
CHROME = "Libs/libchev/VideoChrome.blp"
PLAYER_FILES = (PLAYER, "Libs/libchev/VideoPlayer.lua", CHROME)
DATA = "ReleaseFilmData.lua"
MEDIA = "Media/ReleaseFilm"
RECEIPT = "release_film/approval.json"
SCRIPT = "release_film/script.md"
SCRIPT_APPROVAL = "release_film/script-approval.json"
EMPTY = b"-- No release film has been approved yet.\n"
LOCALES = "enUS esES esMX deDE frFR itIT koKR ptBR ruRU zhCN zhTW".split()
LIMIT = 10 * 1024 * 1024


def sha(data):
    return hashlib.sha256(data).hexdigest()


def series(version):
    match = re.fullmatch(r"v?(\d+\.\d+)\.\d+(?:-(?:alpha|beta)\.\d+)?", version)
    if not match:
        raise ValueError("Invalid target version")
    return match[1]


def draft(root):
    path = root/SCRIPT
    if not path.is_file() or path.is_symlink():
        raise ValueError(f"Write {SCRIPT} and share the script with Chev before producing any assets.")
    text = path.read_text(encoding="utf-8")
    heading, _, body = text.partition("\n")
    match = re.fullmatch(r"# .+ (\d+\.\d+\.0)", heading.strip())
    if not match or not body.strip():
        raise ValueError("Start script.md with '# AddonName X.Y.0' and include the full script below it.")
    return text, {"version":match[1], "script":sha(text.encode("utf-8"))}


def approve_script(root, review):
    _, record = draft(root)
    if review != record["script"]:
        raise ValueError("The draft changed. Share the revised script and get approval first.")
    path = root/SCRIPT_APPROVAL
    if path.is_symlink():
        raise ValueError("Linked script approval")
    path.write_text(json.dumps(record, indent=2) + "\n")
    print("Recorded script approval for", record["version"], "only. The movie still needs review.")


def check_script(root, version=None):
    _, record = draft(root)
    path = root/SCRIPT_APPROVAL
    if (not path.is_file() or path.is_symlink() or json.loads(path.read_text()) != record
            or version is not None and record["version"] != version):
        raise ValueError("Script approval required for this series. Run python3 scripts/release_film.py draft "
                         "and wait for Chev to approve the exact script before production.")
    return record["script"]


def film_size(files):
    # The shared control atlas ships even when no release film is installed.
    # Bind it to review like the Lua player, but count only film bytes here.
    return sum(len(data) for name,data in files.items() if name != CHROME)


def receipt(files, version, movie, script):
    return {"version":version, "preview":movie, "script":script, "files":{n:sha(data) for n,data in sorted(files.items())}}


def token(record):
    return sha(json.dumps(record, sort_keys=True).encode())


def media_names(read):
    """Only load the atlas and cues named by the one approved short."""
    record = json.loads(read(RECEIPT))
    if "legacy" in record:
        if len(record) != 1 or read(DATA) != EMPTY:
            raise ValueError("Unreviewed release film data")
        return []
    names = []
    for name in record.get("files", {}):
        if name in (*PLAYER_FILES, DATA):
            continue
        if not re.fullmatch(MEDIA + r"/(?:Art\.tga|[A-Za-z0-9_-]+\.ogg)", name):
            raise ValueError("Invalid film media path")
        names.append(name)
    files = {name: read(name) for name in (*PLAYER_FILES, DATA, *names)}
    verify(record, files, record.get("version", ""))
    return sorted(names)


def runtime_files(root):
    media = root / MEDIA
    if media.is_symlink():
        raise ValueError("Linked film directory")
    result = {}
    for path in [*(root / name for name in PLAYER_FILES), root / DATA, *sorted(media.glob("*"))]:
        if path.is_symlink() or not path.is_file() or not path.resolve().is_relative_to(root.resolve()):
            raise ValueError("Missing or linked film input " + str(path))
        result[path.relative_to(root).as_posix()] = path.read_bytes()
    return result


def check(root, target, ref=None):
    """Before bumping, when adopting tags, and again from the isolated publisher."""
    if ref:
        def read(name):
            return subprocess.check_output(["git","show",ref+":"+name],cwd=root)
        names = subprocess.check_output(["git","ls-tree","-r","--name-only",ref,"--",MEDIA],cwd=root,text=True).splitlines()
        files = {name:read(name) for name in [*PLAYER_FILES, DATA, *names]}
        record = json.loads(read(RECEIPT))
    else:
        files = runtime_files(root)
        record = json.loads((root / RECEIPT).read_text())
    return verify(record, files, target)


def verify(record, files, target):
    problem = ("Release film approval required for " + target +
               ". Get script approval first, then share the preview MP4 and wait for Chev to approve the cut.")
    if record == {"legacy":series(target)} and set(files)=={*PLAYER_FILES, DATA} and files[DATA]==EMPTY:
        return
    if not isinstance(record,dict) or not re.fullmatch(r"\d+\.\d+\.0",str(record.get("version",""))):
        raise ValueError(problem)
    preview = record.get("preview")
    script = record.get("script")
    if not isinstance(script,str) or not re.fullmatch("[0-9a-f]{64}",script):
        raise ValueError(problem)
    expected = receipt(files,record["version"],preview,script)
    if (series(record["version"]) != series(target) or not re.fullmatch("[0-9a-f]{64}",str(preview))
            or record != dict(expected, approved=token(expected))
            or MEDIA+"/Art.tga" not in files or not files[DATA].startswith(header(record["version"]))
            or film_size(files) > LIMIT):
        raise ValueError(problem + " The installed series or film bytes differ from the review.")
    return record["approved"]


def discord_movie(root, tag, *, source=None):
    """Check or stage only the exact approved first stable cut, never a draft or patch."""
    if not re.fullmatch(r"v?\d+\.\d+\.0", tag):
        return None
    review = check(root, tag)
    if not review:
        return None
    digest = json.loads((root / RECEIPT).read_text())["preview"]
    relative = Path(".local/film-review") / review / "preview.mp4"
    dest = root.resolve() / relative
    if dest.resolve() != dest:
        raise ValueError("Linked Discord video destination")
    path = dest if dest.exists() or source is None else source.resolve() / relative
    if path.resolve() != path or not path.is_file():
        raise ValueError(f"Restore the approved Discord MP4 at {relative} before deploying.")
    if path.stat().st_size > LIMIT:
        raise ValueError("Discord MP4 exceeds the 10 MiB release limit")
    data = path.read_bytes()
    if data[4:8] != b"ftyp" or sha(data) != digest:
        raise ValueError("Discord MP4 differs from the approved preview")
    if path != dest:
        dest.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.NamedTemporaryFile(dir=dest.parent, delete=False) as tmp:
            tmp.write(data)
        Path(tmp.name).replace(dest)
    return data


def movie_form(body, files):
    """Encode an approved MP4 alongside the existing Discord JSON payload."""
    if len(files) != 1 or not re.fullmatch(r"[A-Za-z0-9_-]+\.mp4", files[0][0]):
        raise ValueError("Expected one Discord video")
    name, data = files[0]
    boundary = "film-" + uuid.uuid4().hex
    part = b"--" + boundary.encode()
    return "multipart/form-data; boundary=" + boundary, b"".join([
        part, b'\r\nContent-Disposition: form-data; name="payload_json"\r\n',
        b"Content-Type: application/json\r\n\r\n", body, b"\r\n", part,
        b'\r\nContent-Disposition: form-data; name="files[0]"; filename="', name.encode(),
        b'"\r\nContent-Type: video/mp4\r\n\r\n', data, b"\r\n", part, b"--\r\n"])


def post_discord_movies(root, tag, product, api, bot, targets, histories, notes_present):
    """All channels must confirm the same film before the first written announcement."""
    data = discord_movie(root, tag)
    if data is None:
        return {}
    digest = sha(data)
    title = f"🎬 **{product} {tag}**"
    filename = f"{product}-{tag.replace('.', '-')}-{digest[:16]}.mp4"

    def ours(message):
        author = message.get("author") or {}
        return (author.get("id") == bot and author.get("bot") is True
                and not message.get("webhook_id") and message.get("content") == title)

    def confirmed(channel, message):
        files = message.get("attachments") or []
        if (not ours(message) or message.get("channel_id") != channel
                or not re.fullmatch(r"[0-9]{17,20}", str(message.get("id")))
                or len(files) != 1 or files[0].get("filename") != filename
                or files[0].get("size") != len(data)):
            raise ValueError(f"Unconfirmed or conflicting Discord film in channel {channel}")
        return message["id"]

    found = {}
    for locale, channel in targets.items():
        previous = [m for m in histories[locale] if ours(m)]
        if len(previous) > 1 or (not previous and locale in notes_present):
            raise ValueError(f"Discord film order conflict for {locale}. Inspect history before retrying.")
        if previous:
            found[locale] = confirmed(channel, previous[0])
    for locale, channel in targets.items():
        endpoint = "/channels/" + channel + "/messages"
        if locale not in found:
            payload = {"content": title, "allowed_mentions": {"parse": []}, "flags": 4096,
                       "attachments": [{"id": 0, "filename": filename}],
                       "nonce": sha(f"{product}|{tag}|{channel}|film".encode())[:24],
                       "enforce_nonce": True}
            result = api.request(endpoint, "POST", payload, files=[(filename, data)])
            found[locale] = confirmed(channel, result)
            if confirmed(channel, api.request(endpoint + "/" + found[locale])) != found[locale]:
                raise ValueError("Discord film readback mismatch")
        print(f"{locale}: verified Discord film {found[locale]} ({digest[:16]})", flush=True)
    return found


def header(version):
    return ("-- Approved candidate for " + version + ". Generated by release_film.py.\n").encode()


def lua(value):
    if isinstance(value,dict):
        return "{\n" + ",\n".join("["+lua(k)+"]="+lua(v) for k,v in sorted(value.items())) + "\n}"
    if isinstance(value,list):
        return "{" + ",".join(map(lua,value)) + "}"
    if type(value) not in (bool,int,float,str) or (isinstance(value,str) and re.search(r"[\x00-\x1f|]",value)):
        raise ValueError("Expected simple film data")
    return json.dumps(value,ensure_ascii=False,allow_nan=False)


def resume_audio(media, data):
    """Normal play always uses the unbroken master. A resume needs only a short
    lead-in to the next bar, then a longer clip to the next section, and so on.
    This bounds the installed cost without a full-length copy per seek point.
    """
    from concurrent.futures import ThreadPoolExecutor
    duration = data["duration"]
    if not isinstance(duration, int) or len(data["cues"]) != 1 or data["cues"][0][0] != 0:
        raise ValueError("Resumable films need whole seconds and one master starting at zero")
    name = data["cues"][0][1]
    master = media / (name+".ogg")
    seconds = float(subprocess.check_output(["ffprobe","-v","error","-show_entries","format=duration",
        "-of","csv=p=0",str(master)],text=True))
    if abs(seconds-duration) > .05:
        raise ValueError("Master length differs from the scene")
    def cut(start):
        end = duration
        for unit in (4, 12, 36):
            if start % unit:
                end = min(end, (start//unit+1)*unit)
                break
        subprocess.run(["ffmpeg","-nostdin","-v","error","-y","-ss",str(start),"-i",str(master),
                        "-t",str(end-start),"-ac","1","-ar","24000","-c:a","libvorbis","-q:a","0",
                        str(media/("Join"+str(start)+".ogg"))],check=True)
        return end
    with ThreadPoolExecutor(max_workers=4) as pool:
        data["joins"] = list(pool.map(cut,range(1,duration)))


def compile_film(candidate):
    from PIL import Image
    data = json.loads((candidate/"film.json").read_text())
    resume = data.pop("resumable", False)
    optional_subtitles = data.pop("hasSubtitles", False)
    if not isinstance(optional_subtitles, bool):
        raise ValueError("hasSubtitles must be a boolean")
    if set(data) != {"version","duration","fps","atlas","cues","captions"}:
        raise ValueError("Invalid film description")
    version = data["version"]
    if version != series(version)+".0" or not 1 <= data["duration"] <= 90 or data["fps"] not in (24,30,60):
        raise ValueError("Use a new major/minor series and a film of at most 90 seconds")
    if int(data["duration"]*data["fps"]) != data["duration"]*data["fps"]:
        raise ValueError("Duration must be a whole number of frames")
    captions = data["captions"]
    if set(captions)!=set(LOCALES) or any(set(c)!=set(captions["enUS"]) or
            any(not isinstance(s,str) or not s.strip() for s in c.values()) for c in captions.values()):
        raise ValueError("Missing localized captions")
    media = candidate/MEDIA
    with Image.open(media/"Art.tga") as art:
        w,h = art.size
        if art.format!="TGA" or art.mode!="RGBA" or any(n not in (256,512,1024,2048) for n in art.size):
            raise ValueError("Expected a power-of-two RGBA TGA atlas")
    data.update(width=w,height=h)
    for x,y,a,b in data["atlas"].values():
        if min(a,b)<=0 or min(x,y)<0 or x+a>w or y+b>h:
            raise ValueError("Sprite outside atlas")
    last = 0
    sounds = set()
    for t,name in data["cues"]:
        if not last<=t<data["duration"] or not re.fullmatch("[A-Za-z0-9_-]+",name):
            raise ValueError("Invalid sound cue")
        sounds.add(name+".ogg")
        last = t
    if len(data["cues"])>128 or {p.name for p in media.iterdir()} != {"Art.tga", *sounds}:
        raise ValueError("Unreferenced, missing or excessive media")
    if optional_subtitles:
        data["hasSubtitles"] = True
    if resume:
        resume_audio(media, data)
    body = (candidate/"scene.lua").read_text()
    code = ("local _, ns = ...\nlocal film = "+lua(data)+"\nfilm.scene = function(sprite, caption, t, subtitlesEnabled)\n"+
            body+"\nend\nns.LibChev.releaseFilm = film\n")
    (candidate/DATA).write_bytes(header(version)+code.encode())
    return data


# Export drawing calls from the exact generated Lua, including the same clock.
TRACE = r'''
local ns={LibChev={}}
assert(loadfile(arg[1]))("Preview",ns)
assert(loadfile(arg[2]))("Preview",ns)
local film=ns.LibChev.releaseFilm
local function emit(...)
    for i=1,select("#",...) do
        local v=select(i,...)
        io.write(i==1 and "" or "\t",tostring(v or ""))
    end
    io.write("\n")
end
local function sprite(name,x,y,w,h,a)
    local rect=assert(film.atlas[name],name)
    emit("s",name,x,y,w or rect[3],h or rect[4],a or 1)
end
local function caption(key,x,y,size,width,color,a)
    assert(film.captions.enUS[key],key)
    emit("c",key,x,y,size,width,color,a or 1)
end
local time=-1
local function draw(t)
    local tick=math.floor(t*film.fps+.5)
    assert(tick==time+1)
    time=tick
    film.scene(sprite,caption,t)
    print("-")
end
local step=ns.LibChev.NewFilmClock(film,draw,function() end,function() end)
step(0)
for i=1,film.duration*film.fps-1 do step((i==1 and 1.001 or 1)/film.fps) end
'''


def render(candidate, data, locale, destination):
    from functools import lru_cache
    from PIL import Image, ImageDraw, ImageFont
    fps = data["fps"]
    with Image.open(candidate/MEDIA/"Art.tga") as atlas:
        tiles = {k:atlas.crop((x,y,x+w,y+h)) for k,(x,y,w,h) in data["atlas"].items()}
    opaque = {k:tile.getextrema()[3][0]==255 for k,tile in tiles.items()}
    trace = subprocess.run(["lua5.1","-",str(candidate/PLAYER),str(candidate/DATA)],input=TRACE,
                           capture_output=True,text=True)
    if trace.returncode:
        raise ValueError(trace.stderr)
    scale = 4/3
    @lru_cache(maxsize=128)
    def tile(key,w,h):
        return tiles[key].resize((w,h),Image.Resampling.LANCZOS)
    @lru_cache(maxsize=128)
    def label(key,size,width,color):
        text = data["captions"][locale][key]
        face = "DejaVu Sans:style=Bold"
        if locale in ("zhTW","zhCN","koKR"):
            face = "sans:lang="+locale[:2]
        path = subprocess.check_output(["fc-match","-f","%{file}",face],text=True)
        font = ImageFont.truetype(path,size)
        if font.getlength(text)>width:
            font = ImageFont.truetype(path,max(1,int(size*width/font.getlength(text))))
        l,t,r,b = font.getbbox(text)
        im = Image.new("RGBA",(r-l+4,b-t+4))
        ImageDraw.Draw(im).text((2-l,2-t),text,font=font,fill="#"+color)
        return im
    command = ["ffmpeg","-nostdin","-y","-v","error","-f","rawvideo","-pix_fmt","rgb24","-s","1280x720",
               "-r",str(fps),"-i","pipe:0"]
    cues = data["cues"]
    if cues:
        tracks = []
        for i,(when,name) in enumerate(cues,1):
            command += ["-i",str(candidate/MEDIA/(name+".ogg"))]
            tracks.append(f"[{i}:a]adelay={round(1000*when)}:all=1[a{i}]")
        tracks.append("".join(f"[a{i+1}]" for i in range(len(cues)))+
                      f"amix=inputs={len(cues)}:normalize=0,alimiter=limit=0.9:level=0,apad[a]")
        command += ["-filter_complex",";".join(tracks),"-map","0:v","-map","[a]","-c:a","aac","-b:a","160k"]
    command += ["-t",str(data["duration"]),"-c:v","libx264","-threads","6","-preset","fast","-crf","17",
                "-pix_fmt","yuv420p","-movflags","+faststart",str(destination)]
    frames = trace.stdout.strip().split("\n-")
    if len(frames)-1!=int(fps*data["duration"]):
        raise ValueError("Incomplete timeline")
    with subprocess.Popen(command,stdin=subprocess.PIPE) as proc:
        try:
            for frame in frames[:-1]:
                canvas = Image.new("RGB",(1280,720),"#0a0911")
                calls = [line.split("\t") for line in frame.strip().splitlines()]
                for kind,key,x,y,w,h,*rest in sorted(calls,key=lambda c:c[0],reverse=True):
                    a = float(rest[-1])
                    if not 0<=a<=1:
                        raise ValueError("Invalid opacity")
                    if a==0:
                        continue
                    size = max(1,round(float(w)*scale)),max(1,round(float(h)*scale))
                    image = tile(key,*size) if kind=="s" else label(key,*size,rest[0])
                    xy = round(float(x)*scale-image.width/2),round(float(y)*scale-image.height/2)
                    if kind=="s" and a==1 and opaque.get(key,False):
                        canvas.paste(image,xy)
                    else:
                        mask = image if a==1 else image.getchannel("A").point(lambda p:p*a)
                        canvas.paste(image,xy,mask)
                proc.stdin.write(canvas.tobytes())
        finally:
            proc.stdin.close()
        if proc.wait():
            raise ValueError("Preview encoding failed")
    count = subprocess.check_output(["ffprobe","-v","error","-select_streams","v:0","-show_entries",
                                    "stream=nb_frames","-of","csv=p=0",str(destination)],text=True)
    if int(count)!=len(frames)-1:
        raise ValueError("Preview frame count mismatch")


def preview(root, locale):
    script = check_script(root)
    if not (root/"release_film/build.py").is_file():
        raise ValueError("Author this series' short in release_film/build.py first. See LibChev docs/RELEASE_FILMS.md.")
    reviews = root/".local/film-review"
    reviews.mkdir(exist_ok=True,parents=True)
    with tempfile.TemporaryDirectory(dir=reviews) as temp:
        candidate = Path(temp)
        (candidate/MEDIA).mkdir(parents=True)
        (candidate/PLAYER).parent.mkdir(parents=True)
        for rel in PLAYER_FILES:
            shutil.copyfile(root/rel,candidate/rel)
        subprocess.run([sys.executable,str(root/"release_film/build.py"),str(candidate)],check=True,cwd=root)
        data = compile_film(candidate)
        if script != check_script(root, data["version"]):
            raise ValueError("The approved script changed during the build.")
        files = runtime_files(candidate)
        if film_size(files) > LIMIT:
            raise ValueError("Film is over the 10 MiB installed limit")
        mp4 = candidate/"preview.mp4"
        render(candidate,data,locale,mp4)
        record = receipt(files,data["version"],sha(mp4.read_bytes()),script)
        review = token(record)
        path = reviews/review
        if not path.exists():
            candidate.rename(path)
        print("Review:",path/"preview.mp4")
        print("After the author's explicit approval only: python3 scripts/release_film.py approve",review)
        return path


def approve(root, review):
    if not re.fullmatch("[0-9a-f]{64}",review):
        raise ValueError("Specify the review ID printed alongside the preview")
    candidate = root/".local/film-review"/review
    files = runtime_files(candidate)
    version = json.loads((candidate/"film.json").read_text())["version"]
    record = receipt(files,version,sha((candidate/"preview.mp4").read_bytes()),check_script(root,version))
    if token(record)!=review or any((root/n).read_bytes()!=files[n] for n in PLAYER_FILES):
        raise ValueError("The movie, player or film assets changed. Render a new preview.")
    record["approved"] = review
    verify(record, files, record["version"])
    # Only replace the previous managed set. Never prune arbitrary files.
    previous = json.loads((root/RECEIPT).read_text())
    old = runtime_files(root)
    for name, data in old.items():
        if name in PLAYER_FILES or (name==DATA and data==EMPTY): continue
        if previous.get("files",{}).get(name)!=sha(data):
            raise ValueError("Unmanaged or edited film file: "+name)
    (root/MEDIA).mkdir(parents=True,exist_ok=True)
    for name,data in files.items():
        if name not in PLAYER_FILES:
            (root/name).write_bytes(data)
    for name in old.keys()-files.keys():
        (root/name).unlink()
    (root/RECEIPT).write_text(json.dumps(record,sort_keys=True,indent=2)+"\n")
    check(root,record["version"])
    print("Installed approved short for",record["version"],"locally. Review and commit the generated files.")


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action",required=True)
    commands.add_parser("draft", help="show the full script and its review ID")
    commands.add_parser("approve-script", help="record explicit script approval only").add_argument("review")
    commands.add_parser("check-script", help="require the approved script before production").add_argument("version")
    commands.add_parser("preview").add_argument("--locale",default="enUS",choices=LOCALES)
    commands.add_parser("approve").add_argument("review")
    commands.add_parser("check").add_argument("version")
    commands.add_parser("check-deploy").add_argument("version")
    args = parser.parse_args()
    try:
        if args.action=="draft":
            text, record = draft(ROOT)
            print(text)
            print("Script review ID:",record["script"])
            print("Wait for explicit script approval before recording voices or creating artwork.")
        elif args.action=="approve-script": approve_script(ROOT,args.review)
        elif args.action=="check-script": check_script(ROOT,args.version)
        elif args.action=="preview": preview(ROOT,args.locale)
        elif args.action=="approve": approve(ROOT,args.review)
        else:
            check(ROOT,args.version)
            if args.action=="check-deploy":
                discord_movie(ROOT,args.version)
    except (OSError,ValueError,subprocess.CalledProcessError) as ex:
        parser.error(str(ex))
