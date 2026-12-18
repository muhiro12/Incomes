#!/usr/bin/env python3
"""Build and exercise the sample only on My Mac (Designed for iPad)."""

import argparse
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time

from check import HOST, PORT
from prepare import HERE, NAME, prepare
from verify import verify


def listeners():
    result = subprocess.run(["lsof", "-nP", "-Fpn", f"-iTCP:{PORT}", "-sTCP:LISTEN"],
                            capture_output=True, text=True)
    if result.returncode not in (0, 1) or result.stderr:
        raise RuntimeError("Cannot inspect the sample port")
    # macOS lsof also emits a file descriptor field for each socket.
    return [field for field in result.stdout.splitlines() if not field.startswith("f")]


def finish(process):
    if process.poll() is None:
        process.terminate()
        try:
            process.wait(timeout=10)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()
    deadline = time.monotonic() + 5
    while listeners():
        if time.monotonic() >= deadline:
            raise RuntimeError("The sample port is still occupied after the test")
        time.sleep(0.25)


def exercise(command, directory, token):
    if listeners():
        raise RuntimeError("The sample port is already in use")
    log = directory / "test.log"
    with log.open("w") as output, subprocess.Popen(
        command + ["test-without-building", "-parallel-testing-enabled", "NO"],
        cwd=directory, stdout=output, stderr=subprocess.STDOUT,
    ) as process:
        try:
            deadline = time.monotonic() + 120
            while time.monotonic() < deadline:
                ready = re.search(r"Incomes sample ready (\d+)", log.read_text())
                if ready:
                    break
                if process.poll() is not None:
                    raise RuntimeError("The Designed for iPad test did not start the sample")
                time.sleep(0.25)
            else:
                raise TimeoutError("Timed out waiting for the sample")
            pid = ready.group(1)
            if listeners() != [f"p{pid}", f"n{HOST}:{PORT}"]:
                raise RuntimeError("Unexpected listener or owner")
            print("Designed for iPad sample listening on loopback", flush=True)
            subprocess.run([sys.executable, HERE / "check.py"], check=True,
                           env={**os.environ, "INCOMES_MCP_TOKEN": token}, timeout=45)
            if process.wait(timeout=90):
                raise RuntimeError("Hosted test failed")
        finally:
            finish(process)
            if process.poll() != 0:
                for line in log.read_text().splitlines():
                    if "error:" in line.lower() or "failed" in line.lower():
                        print(line.replace(token, "[redacted]")[:300], file=sys.stderr)
    print("Sample stopped and port released")


def run(directory, integration=False):
    token = prepare(directory, integration)
    command = ["xcodebuild", "-project", f"{NAME}.xcodeproj", "-scheme", NAME,
               "-configuration", "Debug", "-derivedDataPath", str(directory / "DerivedData")]
    destinations = subprocess.check_output(command + ["-showdestinations"], cwd=directory, text=True)
    mac, = re.findall(r"platform:macOS, arch:arm64, variant:Designed for [^}]+? id:([^,]+),", destinations)
    command += ["-destination", f"id={mac},arch=arm64"]
    subprocess.run(command + ["-quiet", "build-for-testing"], cwd=directory, check=True)
    app = directory / "DerivedData/Build/Products/Debug-iphoneos" / f"{NAME}.app"
    verify(app)
    if integration:
        os.environ["INCOMES_INTEGRATION"] = "1"
    else:
        os.environ.pop("INCOMES_INTEGRATION", None)
    exercise(command, directory, token)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--integration", action="store_true")
    options = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="IncomesMCPSample-") as workspace:
        run(Path(workspace), options.integration)
