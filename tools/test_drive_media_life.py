#!/usr/bin/env python3
"""Compare synthetic drive media-life reads with the GoFish v0.27.0 decoder."""
import json
import os
import subprocess
import tempfile
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
FIELD = "PredictedMediaLifeLeftPercent"
CASES = (
    ("missing", {}, {"ok": True, "value": None}),
    ("null", {FIELD: None}, {"ok": True, "value": None}),
    ("zero", {FIELD: 0}, {"ok": True, "value": 0}),
    ("fractional", {FIELD: 37.5}, {"ok": True, "value": 37.5}),
    ("above_typical_range", {FIELD: 101.25}, {"ok": True, "value": 101.25}),
    ("string", {FIELD: "37.5"}, {"ok": False}),
    ("boolean", {FIELD: True}, {"ok": False}),
)


def main():
    env = {**os.environ, "RUST_LOG": "error"}
    fixture = json.dumps([body for _, body, _ in CASES], allow_nan=False)
    with tempfile.TemporaryDirectory(prefix="moonredfish-drive-media-life-") as tmp:
        binary = Path(tmp) / "gofish-compare"
        subprocess.run(
            ["go", "build", "-mod=readonly", "-o", str(binary), "."],
            cwd=REPO / "tools/gofish", env=env, check=True, timeout=180,
        )
        build_info = subprocess.check_output(["go", "version", "-m", str(binary)], text=True, env=env)
        assert "\tdep\tgithub.com/stmcginnis/gofish\tv0.27.0\t" in build_info
        commands = {
            "moonredfish": ["moon", "run", "--frozen", "--target", "native", "--deny-warn", "-j", "2",
                           "examples/compare", "--"],
            "GoFish v0.27.0": [str(binary)],
        }
        for name, command in commands.items():
            actual = json.loads(subprocess.check_output(
                command + ["drive-media-life", fixture], cwd=REPO, env=env, timeout=180,
            ))
            assert len(actual) == len(CASES), f"{name}: incomplete comparison"
            for observed, (case, _, expected) in zip(actual, CASES):
                assert observed == expected, f"{name}: unexpected media-life result for {case}"
    print(f"Drive media life: {len(CASES)}/{len(CASES)} selected comparisons with GoFish v0.27.0 passed")


if __name__ == "__main__":
    main()
