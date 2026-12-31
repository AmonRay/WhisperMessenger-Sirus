"""Exercise the Sirus staging rules without requiring a system zip binary."""
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path


class PackageSirusTests(unittest.TestCase):
    def test_only_client_textures_reach_zip(self):
        bash = Path("C:/Program Files/Git/bin/bash.exe")
        if not bash.exists():
            bash = shutil.which("bash")
        if not bash:
            self.skipTest("requires bash")
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            for name in "scripts Core Locale Media Model Persistence Transport UI Util".split():
                (root / name).mkdir()
            for name in ("Bindings.xml", "Bootstrap.lua", "LICENSE", "Media/icon.tga", "Media/icon.png"):
                (root / name).touch()
            (root / "WhisperMessenger.toc").write_text("Bootstrap.lua\n")
            script = Path(__file__).resolve().parents[2] / "scripts/package-sirus.sh"
            shutil.copy(script, root / "scripts")
            subprocess.run(
                [str(bash), "-c", """
                zip() { test -f "$6/Media/icon.tga" && test ! -f "$6/Media/icon.png"; }
                source scripts/package-sirus.sh test
                """],
                cwd=root, check=True,
            )
            self.assertTrue((root / "Media/icon.png").is_file())
