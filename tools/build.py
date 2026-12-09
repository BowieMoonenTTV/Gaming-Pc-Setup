"""Assemble the standalone Windows batch from PowerShell and WinForms sources."""
from argparse import ArgumentParser
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "src"
ARTIFACT = ROOT / "pc-ready-kit.bat"
ENGINE = (
    "EngineBootstrap.ps1", "HardwareInventory.ps1", "RamBios.ps1", "WindowsPreferences.ps1",
    "DriversAndRepair.ps1", "Apps.ps1", "RestorePoint.ps1", "RunModes.ps1", "Progress.ps1",
)
UI = ("AppIcon.cs", "SetupWindow.cs", "DisplaySupport.cs", "HWiNFOFeed.cs", "WorkerProcess.cs")


def render():
    imports = {}
    classes = []
    for name in UI:
        code = (SOURCE / name).read_text(encoding="utf-8")
        start = re.match(r"(?:using [^;\n]+;\n)+\n*", code)
        if start:
            for directive in start[0].strip().splitlines():
                imports.setdefault(directive, None)
            code = code[start.end():]
        classes.append(code.rstrip())
    csharp = "\n".join(imports) + "\n\n" + "\n\n".join(classes) + "\n"
    engine = "\n\n".join((SOURCE / file).read_text(encoding="utf-8").rstrip() for file in ENGINE)
    header = (SOURCE / "Launcher.bat").read_text(encoding="utf-8").rstrip()
    gui = (SOURCE / "LaunchGui.ps1").read_text(encoding="utf-8").rstrip()
    text = f"{header}\n:SETUP_ENGINE\n{engine}\n:SETUP_GUI\n{gui}\n:WINDOW_SOURCE\n{csharp}"
    return text.replace("\n", "\r\n").encode("ascii")


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Verify the checked-in batch matches the sources")
    args = parser.parse_args()
    expected = render()
    if args.check:
        if ARTIFACT.read_bytes() != expected:
            raise SystemExit("Batch differs from source. Run python tools/build.py.")
        print("Standalone batch matches the source.")
    else:
        ARTIFACT.write_bytes(expected)
        print(ARTIFACT.name)
