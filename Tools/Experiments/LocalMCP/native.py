#!/usr/bin/env python3
"""Exercise the signed native Debug app's in-memory probe, never a distributed app."""

import os
from pathlib import Path
import plistlib
import secrets
import subprocess
import sys
import time

from check import HOST, PORT, run_client
from run import finish, listeners

APP_ID = "com.muhiro12.Incomes"
DEBUG_CAPABILITIES = {
    "com.apple.security.app-sandbox",
    "com.apple.security.get-task-allow",
}
REQUIRED = DEBUG_CAPABILITIES | {"com.apple.security.network.server"}


def check_native(info, signed):
    if (info.get("CFBundleIdentifier") != APP_ID or
            info.get("CFBundleDisplayName") != "Incomes (Debug)" or
            info.get("IncomesDevelopmentPreferencesSuite") != "Incomes.Development" or
            info.get("CFBundleExecutable") != "Incomes" or
            info.get("CFBundleSupportedPlatforms") != ["MacOSX"]):
        raise ValueError("Expected the native Incomes development app")
    if {"CFBundleURLTypes", "UTExportedTypeDeclarations", "CFBundleDocumentTypes"} & info.keys():
        raise ValueError("Unexpected URL or document registration")
    check_signature(signed, APP_ID, REQUIRED, {
        "com.apple.security.network.client", "com.apple.security.files.user-selected.read-write",
    })


def check_signature(signed, bundle_id, required, optional):
    if not all(signed.get(key) is True for key in required):
        raise ValueError("Missing required development capabilities")
    allowed = required | optional | {
        "com.apple.developer.team-identifier",
        "com.apple.application-identifier",
    }
    if signed.keys() - allowed:
        raise ValueError("Unexpected signed capabilities")
    if "com.apple.application-identifier" in signed:
        team = signed.get("com.apple.developer.team-identifier")
        if not team or signed["com.apple.application-identifier"] != f"{team}.{bundle_id}":
            raise ValueError("Unexpected signed identity")


def signed_entitlements(bundle):
    return plistlib.loads(subprocess.check_output(["codesign", "-d", "--entitlements", "-", "--xml", bundle]))


def verified_executable(app):
    contents = app.resolve(strict=True) / "Contents"
    subprocess.run(["codesign", "--verify", "--strict", "--deep", app], check=True)
    check_native(plistlib.loads((contents / "Info.plist").read_bytes()), signed_entitlements(app))
    for plugin in (contents / "PlugIns").glob("*"):
        if plugin.name != "Widgets.appex":
            raise ValueError("Unexpected embedded extension")
        check_signature(signed_entitlements(plugin), APP_ID + ".Widgets", DEBUG_CAPABILITIES, set())
    return contents / "MacOS/Incomes"


def run_native(app):
    executable = verified_executable(app)
    if listeners():
        raise RuntimeError("The sample port is already in use")
    token = secrets.token_hex(32)
    with subprocess.Popen([executable, "--incomes-local-mcp-probe"],
                          env={**os.environ, "INCOMES_MCP_TOKEN": token}) as process:
        try:
            expected = [f"p{process.pid}", f"n{HOST}:{PORT}"]
            deadline = time.monotonic() + 30
            while not listeners() and time.monotonic() < deadline and process.poll() is None:
                time.sleep(0.2)
            os.environ["INCOMES_MCP_TOKEN"] = token
            for _ in range(2):
                if process.poll() is not None or listeners() != expected:
                    raise RuntimeError("Native probe did not acquire the loopback port")
                run_client("native")
        finally:
            finish(process)
    print("Native probe stopped and port released")


if __name__ == "__main__":
    run_native(Path(sys.argv[1]))
