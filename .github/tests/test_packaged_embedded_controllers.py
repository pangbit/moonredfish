"""Compile and run an external application against an already packaged SDK."""
import argparse
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
from test_packaged_inventory import ROOT, module_version


def main(archive):
    with tempfile.TemporaryDirectory(prefix="moonredfish-embedded-consumer-") as directory:
        workspace = Path(directory)
        sdk = workspace / "sdk"
        with zipfile.ZipFile(archive) as package:
            package.extractall(sdk)

        dependency = ROOT / ".mooncakes" / "moonbitlang" / "async"
        shutil.copytree(dependency, workspace / ".mooncakes" / "moonbitlang" / "async")
        app = workspace / "consumer"
        app.mkdir()
        (app / "moon.mod").write_text(
            'name = "example/embedded-controllers"\nversion = "0.1.0"\n'
            f'import {{ "pangbit/moonredfish@{module_version(sdk)}", '
            f'"moonbitlang/async@{module_version(dependency)}" }}\n',
            encoding="utf-8",
        )
        (app / "moon.pkg").write_text(
            'import { "pangbit/moonredfish" }\npkgtype(kind: "executable")\nsupported_targets = "native"\n',
            encoding="utf-8",
        )
        shutil.copyfile(Path(__file__).with_name("embedded_controllers.mbt"), app / "main.mbt")
        subprocess.run(["moon", "work", "init", "consumer", "sdk"], cwd=workspace, check=True)
        subprocess.run(
            ["moon", "run", ".", "--frozen", "--target", "native", "--deny-warn"],
            cwd=app, check=True,
        )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "archive", type=Path, nargs="?",
        default=ROOT / "_build" / "publish" / f"pangbit-moonredfish-{module_version(ROOT)}.zip",
    )
    main(parser.parse_args().archive)
