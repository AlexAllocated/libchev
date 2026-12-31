import json
from pathlib import Path
import tempfile
import unittest
import sys

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"scripts"))
import release_film as film


class Review(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        for name,data in [(film.DATA,film.EMPTY),*((n,b"player") for n in film.PLAYER_FILES),(film.RECEIPT,b'{"legacy":"1.20"}')]:
            path = self.root/name
            path.parent.mkdir(exist_ok=True,parents=True)
            path.write_bytes(data)

    def script(self, version, body="Test script"):
        (self.root/film.SCRIPT).write_text(f"# Example {version}\n\n{body}\n")
        return film.draft(self.root)[1]["script"]

    def test_script_required_before_production(self):
        build=self.root/"release_film/build.py"
        build.write_text("raise RuntimeError('must never run')")
        with self.assertRaisesRegex(ValueError,"script.md"):
            film.preview(self.root,"enUS")
        first=self.script("1.21.0")
        with self.assertRaisesRegex(ValueError,"Script approval"):
            film.preview(self.root,"enUS")
        second=self.script("1.21.0","Revised dialogue")
        with self.assertRaisesRegex(ValueError,"draft changed"):
            film.approve_script(self.root,first)
        film.approve_script(self.root,second)
        self.assertEqual(film.check_script(self.root,"1.21.0"),second)
        with self.assertRaises(ValueError):
            film.check_script(self.root,"1.22.0")
        with self.assertRaises(ValueError):
            film.check(self.root,"1.21.0")
        self.script("1.21.0","Edited after approval")
        with self.assertRaisesRegex(ValueError,"Script approval"):
            film.preview(self.root,"enUS")

    def test_preview_bound_to_exact_script(self):
        review,_=self.draft("1.21.0")
        new_script=self.script("1.21.0","New ending")
        with self.assertRaisesRegex(ValueError,"Script approval"):
            film.approve(self.root,review)
        film.approve_script(self.root,new_script)
        with self.assertRaisesRegex(ValueError,"Render a new preview"):
            film.approve(self.root,review)
        film.check(self.root,"1.20.1")

    def draft(self, version, sound=False):
        script=self.script(version)
        film.approve_script(self.root,script)
        files = {film.DATA:film.header(version)+b"scene",**dict.fromkeys(film.PLAYER_FILES,b"player"),film.MEDIA+"/Art.tga":b"test"}
        if sound:
            files[film.MEDIA+"/pop.ogg"] = b"pop"
        code = film.token(film.receipt(files,version,film.sha(b"\0\0\0\x18ftypmp42movie"),script))
        path = self.root/".local/film-review"/code
        for name,data in files.items():
            (path/name).parent.mkdir(parents=True,exist_ok=True)
            (path/name).write_bytes(data)
        (path/"preview.mp4").write_bytes(b"\0\0\0\x18ftypmp42movie")
        (path/"film.json").write_text(json.dumps({"version":version}))
        return code,path

    def test_discord_movie(self):
        self.assertIsNone(film.discord_movie(self.root, "v1.20.0"))
        code, path = self.draft("1.21.0")
        film.approve(self.root, code)
        for tag in ("v1.21.1", "v1.21.0-beta.1"):
            self.assertIsNone(film.discord_movie(self.root, tag))
        movie = path/"preview.mp4"
        original = movie.read_bytes()
        snapshot = self.root/"checkout"
        for name in [*film.runtime_files(self.root), film.RECEIPT]:
            (snapshot/name).parent.mkdir(parents=True,exist_ok=True)
            (snapshot/name).write_bytes((self.root/name).read_bytes())
        with self.assertRaisesRegex(ValueError,"Restore"):
            film.discord_movie(snapshot, "v1.21.0")
        self.assertEqual(film.discord_movie(snapshot, "v1.21.0", source=self.root), original)
        movie.write_bytes(original+b"edit")
        with self.assertRaisesRegex(ValueError,"differs"):
            film.discord_movie(self.root, "v1.21.0")
        self.assertEqual(film.discord_movie(snapshot, "v1.21.0"), original)
        movie.unlink()
        movie.symlink_to(snapshot/movie.relative_to(self.root))
        with self.assertRaisesRegex(ValueError,"Linked"):
            film.discord_movie(self.root, "v1.21.0")
        kind, body = film.movie_form(b"{}", [("clip.mp4",original)])
        self.assertIn("boundary=",kind)
        self.assertIn(original,body)
        self.assertIn(b"video/mp4",body)
        with self.assertRaises(ValueError):
            film.movie_form(b"{}", [("../clip.mp4",original)])

    def test_discord_resume(self):
        code,path = self.draft("1.21.0")
        film.approve(self.root,code)
        targets = {"enUS":"10","deDE":"20"}
        histories = {k:[] for k in targets}
        attempts = []
        case = self
        class Bot:
            def request(self, endpoint, method="GET", payload=None, *, files=None):
                channel = endpoint.split("/")[2]
                messages = histories["enUS" if channel=="10" else "deDE"]
                if method=="GET":
                    return messages[0]
                attempts.append((channel,payload["nonce"]))
                case.assertTrue(payload["enforce_nonce"])
                case.assertEqual(payload["allowed_mentions"], {"parse":[]})
                if len(attempts)==2:
                    raise OSError("offline")
                name,content = files[0]
                case.assertEqual(content,(path/"preview.mp4").read_bytes())
                message = {"author":{"id":"bot","bot":True},"content":payload["content"],
                           "channel_id":channel,"id":channel+"000000000000000",
                           "attachments":[{"filename":name,"size":len(content)}]}
                messages.append(message)
                return message
        def post(notes=()):
            return film.post_discord_movies(self.root,"v1.21.0","Example",Bot(),"bot",targets,histories,notes)
        with self.assertRaisesRegex(ValueError,"order"):
            post(["deDE"])
        self.assertFalse(attempts)
        with self.assertRaises(OSError):
            post()
        self.assertEqual(len(post()),2)
        self.assertEqual(len(post(targets)),2)
        self.assertEqual(len(attempts),3)
        self.assertEqual(attempts[1],attempts[2])
        histories["deDE"][0]["attachments"][0]["size"] += 1
        with self.assertRaisesRegex(ValueError,"conflicting"):
            post()

    def test_lifecycle(self):
        film.check(self.root,"1.20.3")
        code,_ = self.draft("1.21.0",True)
        with self.assertRaises(ValueError):
            film.check(self.root,"1.21.0")
        film.approve(self.root,code)
        for target in ("1.21.0","v1.21.0-beta.2","1.21.3"):
            self.assertEqual(film.check(self.root,target),code)
        with self.assertRaises(ValueError):
            film.check(self.root,"2.0.0")
        replacement,_ = self.draft("2.0.0")
        self.assertEqual(film.check(self.root,"1.21.4"),code)
        film.approve(self.root,replacement)
        self.assertFalse((self.root/film.MEDIA/"pop.ogg").exists())
        self.assertEqual(film.media_names(lambda name:(self.root/name).read_bytes()), [film.MEDIA+"/Art.tga"])
        (self.root/film.DATA).write_text("revised")
        with self.assertRaises(ValueError):
            film.check(self.root,"2.0.0")

    def test_packaging_and_approval_receipt(self):
        read = lambda name:(self.root/name).read_bytes()
        self.assertEqual(film.media_names(read), [])
        (self.root/film.DATA).write_text("unreviewed")
        with self.assertRaises(ValueError):
            film.media_names(read)
        (self.root/film.DATA).write_bytes(film.EMPTY)
        code, _ = self.draft("2.0.0", True)
        film.approve(self.root, code)
        self.assertEqual(len(film.media_names(read)), 2)
        record = json.loads(read(film.RECEIPT))
        record["preview"] = "1" * 64
        (self.root/film.RECEIPT).write_text(json.dumps(record))
        with self.assertRaises(ValueError):
            film.check(self.root,"2.0.1")
        with self.assertRaises(ValueError):
            film.media_names(read)

    def test_rejects_changes_before_approval(self):
        for i,thing in enumerate(["preview.mp4",film.DATA,*film.PLAYER_FILES,film.MEDIA+"/Art.tga"]):
            code,path=self.draft(f"1.{21+i}.0")
            (path/thing).write_bytes(b"edited")
            with self.assertRaises(ValueError):
                film.approve(self.root,code)
            film.check(self.root,"1.20.0")


if __name__=="__main__":
    unittest.main()
