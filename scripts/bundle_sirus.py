"""Pack the Reborn TOC into fewer Lua chunks, preserving file scope and load order."""
from pathlib import Path
import sys


MODULES_PER_FILE = 48


def bundle(root, stage):
    toc = "WhisperMessenger.toc"
    output = []
    modules = []
    number = 0

    def flush():
        nonlocal number
        if not modules:
            return
        number += 1
        name = f"Modules{number:02}.lua"
        (stage / name).write_bytes("".join(modules).encode("utf-8"))
        output.append(name)
        modules.clear()

    for line in (root / toc).read_text(encoding="utf-8-sig").splitlines():
        path = line.strip()
        if path.startswith("#") or not path:
            output.append(line)
            continue
        if not path.lower().endswith(".lua"):
            raise ValueError(f"Unexpected Reborn TOC entry: {path}")
        source = (root / path.replace("\\", "/")).read_text(encoding="utf-8-sig")
        # A separate function gives each module its own locals, varargs and return.
        modules.append(f"-- {path}\ndo\n(function(...)\n{source}\nend)(...)\nend\n")
        if len(modules) == MODULES_PER_FILE:
            flush()
    flush()
    (stage / toc).write_bytes(("\n".join(output) + "\n").encode("utf-8"))


if __name__ == "__main__":
    bundle(Path(__file__).resolve().parents[1], Path(sys.argv[1]))
