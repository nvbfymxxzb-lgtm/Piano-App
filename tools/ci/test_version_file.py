"""Settings says which version is on the iPad. The one-click installer downloads the code packed by GitHub, which fills in
App/PianoTutor/Resources/version.txt as it packs (.gitattributes). `git archive` packs the same way."""
import io
import pathlib
import re
import subprocess
import tarfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
FILE = "App/PianoTutor/Resources/version.txt"


def git(*args):
    # The cloud's container runs as another user than the one that owns the checkout.
    return subprocess.run(["git", "-c", "safe.directory=*", *args], cwd=ROOT, check=True, capture_output=True).stdout


class VersionFile(unittest.TestCase):
    def test_a_packed_copy_has_the_commit_its_day_and_its_moment(self):
        with tarfile.open(fileobj=io.BytesIO(git("archive", "HEAD", FILE))) as packed:
            text = packed.extractfile(FILE).read().decode()
        self.assertRegex(text, re.compile(r"\A[0-9a-f]{7,40} \d{4}-\d\d-\d\d\n\d{9,11}\n\Z"))
        self.assertEqual(text, git("log", "-1", "--format=%h %cs%n%ct").decode())

    def test_the_app_is_built_with_it(self):
        self.assertIn(f"- path: {FILE}\n        buildPhase: resources", (ROOT / "project.yml").read_text())


if __name__ == "__main__":
    unittest.main()
