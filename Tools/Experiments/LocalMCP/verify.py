#!/usr/bin/env python3
"""Check the built iOS sample's identity and capabilities before installation."""

from pathlib import Path
import plistlib
import subprocess
import sys

from prepare import BUNDLE, NAME


def check(info, entitlements):
    if info.get("CFBundleIdentifier") != BUNDLE or info.get("CFBundleExecutable") != NAME:
        raise ValueError("Unexpected app identity")
    if info.get("CFBundleSupportedPlatforms") != ["iPhoneOS"]:
        raise ValueError("Expected an iOS device build")
    for key in ("CFBundleURLTypes", "CFBundleDocumentTypes", "UTExportedTypeDeclarations",
                "UTImportedTypeDeclarations", "UIBackgroundModes", "NSUserActivityTypes"):
        if key in info:
            raise ValueError(f"Unexpected registration: {key}")
    team = entitlements.get("com.apple.developer.team-identifier")
    if not team or entitlements.get("application-identifier") != f"{team}.{BUNDLE}":
        raise ValueError("Unexpected signed identity")
    if entitlements.get("get-task-allow") is not True:
        raise ValueError("Expected development signing")
    if entitlements.get("keychain-access-groups", []) not in ([], [f"{team}.{BUNDLE}"]):
        raise ValueError("Unexpected keychain sharing")
    unexpected = set(entitlements) - {
        "application-identifier", "com.apple.developer.team-identifier",
        "get-task-allow", "keychain-access-groups",
    }
    if unexpected:
        raise ValueError(f"Unexpected entitlements: {sorted(unexpected)}")


def verify(app):
    if app.name != f"{NAME}.app" or any((app / name).exists() for name in
                                       ("Watch", "AppClips", "Metadata.appintents")):
        raise ValueError("Unexpected app or embedded components")
    plugins = app / "PlugIns"
    if plugins.exists():
        test = plugins / f"{NAME}Tests.xctest"
        if set(plugins.iterdir()) - {test, plugins / f"{test.name}.dSYM"}:
            raise ValueError("Unexpected embedded extension")
        if plistlib.loads((test / "Info.plist").read_bytes())["CFBundleIdentifier"] != BUNDLE + "Tests":
            raise ValueError("Unexpected test bundle")
    subprocess.run(["codesign", "--verify", "--deep", "--strict", app], check=True)
    signed = subprocess.check_output(["codesign", "-d", "--entitlements", "-", "--xml", app])
    check(plistlib.loads((app / "Info.plist").read_bytes()), plistlib.loads(signed))


if __name__ == "__main__":
    verify(Path(sys.argv[1]))
    print(f"Verified isolated iOS development build: {BUNDLE}")
