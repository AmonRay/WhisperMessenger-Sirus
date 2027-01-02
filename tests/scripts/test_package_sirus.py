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
            (root / "Core/First.lua").write_text("local name, ns = ...; ns.first = name; return ns")
            (root / "Bootstrap.lua").write_text("local name, ns = ...; assert(name == ns.first)")
            (root / "WhisperMessenger.toc").write_text("## Interface: 50400\nCore\\First.lua\nBootstrap.lua\n")
            script = Path(__file__).resolve().parents[2] / "scripts/package-sirus.sh"
            shutil.copy(script, root / "scripts")
            bundler = script.with_name("bundle_sirus.py")
            shutil.copy(bundler, root / "scripts")
            subprocess.run(
                [str(bash), "-c", """
                zip() { cp -R "$6" ../../result; }
                source scripts/package-sirus.sh test
                """],
                cwd=root, check=True,
            )
            result = root / "result"
            self.assertTrue((result / "Media/icon.tga").is_file())
            self.assertFalse((result / "Media/icon.png").exists())
            self.assertTrue((root / "Media/icon.png").is_file())
            toc = (result / "WhisperMessenger.toc").read_text()
            self.assertIn("## Interface: 50400", toc)
            chunks = [line for line in toc.splitlines() if line.endswith(".lua")]
            self.assertEqual(len(chunks), 1, "combine modules to reduce startup file opens")
            packed = (result / chunks[0]).read_text()
            self.assertLess(packed.index("ns.first = name"), packed.index("assert(name == ns.first)"))
