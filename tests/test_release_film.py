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
        for name,data in [(film.DATA,film.EMPTY),(film.PLAYER,b"player"),(film.RECEIPT,b'{"legacy":"1.20"}')]:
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
        files = {film.DATA:film.header(version)+b"scene",film.PLAYER:b"player",film.MEDIA+"/Art.tga":b"test"}
        if sound:
            files[film.MEDIA+"/pop.ogg"] = b"pop"
        code = film.token(film.receipt(files,version,film.sha(b"movie"),script))
        path = self.root/".local/film-review"/code
        for name,data in files.items():
            (path/name).parent.mkdir(parents=True,exist_ok=True)
            (path/name).write_bytes(data)
        (path/"preview.mp4").write_bytes(b"movie")
        (path/"film.json").write_text(json.dumps({"version":version}))
        return code,path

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
        for i,thing in enumerate(["preview.mp4",film.DATA,film.PLAYER,film.MEDIA+"/Art.tga"]):
            code,path=self.draft(f"1.{21+i}.0")
            (path/thing).write_bytes(b"edited")
            with self.assertRaises(ValueError):
                film.approve(self.root,code)
            film.check(self.root,"1.20.0")


if __name__=="__main__":
    unittest.main()
