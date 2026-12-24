#!/usr/bin/env python3
"""Build a sandboxed Mac sample and let Codex launch its executable over stdio."""

import json
import os
from pathlib import Path
import plistlib
import select
import shutil
import subprocess
import tempfile
import uuid

from check import SERVER, check_codex
from native import check_signature, signed_entitlements
from prepare import PROJECT, ROOT, copy_integration_sources

NAME = "IncomesStdioSample"
BUNDLE = "com.example." + NAME


def project_spec():
    original = json.loads(subprocess.check_output([
        "plutil", "-convert", "json", "-o", "-", PROJECT / "project.xcproj",
    ]))
    app, = [target for target in original["targets"] if target["name"] == "Incomes"]
    settings = app["build-settings"]
    return {
        "configurations": ["Debug"],
        "default-configuration": "Debug",
        "localizations": original["localizations"],
        "packages": original["packages"],
        "files": [
            {"path": "IncomesLibrary"},
            {"kind": "folder", "path": "Incomes", "target-membership": [NAME]},
            {"kind": "group", "name": "Products", "children": [
                {"path": f"<PRODUCTS>/{NAME}.app", "type": "wrapper.application", "index": False,
                 "id": "ADCF36A624A1D0F40011D6F5"},
            ]},
        ],
        "targets": [{
            "id": app["id"],
            "name": NAME,
            "product": f"Products/{NAME}.app",
            "product-type": "application",
            "build-phases": ["compile-sources", "frameworks", "resources"],
            "package-product-members": app["package-product-members"],
            "build-settings": {
                **{key: settings[key] for key in (
                    "SWIFT_VERSION", "SWIFT_DEFAULT_ACTOR_ISOLATION", "SWIFT_APPROACHABLE_CONCURRENCY",
                    "MACOSX_DEPLOYMENT_TARGET",
                )},
                "EXCLUDED_SOURCE_FILE_NAMES": settings["INCOMES_MAC_EXCLUSIONS"],
                "ENABLE_APP_SANDBOX": "YES",
                "GENERATE_INFOPLIST_FILE": "YES",
                "PRODUCT_BUNDLE_IDENTIFIER": BUNDLE,
                "PRODUCT_NAME": NAME,
                "CODE_SIGN_IDENTITY": "-",
                "CODE_SIGN_STYLE": "Manual",
                "SWIFT_OPTIMIZATION_LEVEL": "-Onone",
                "ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS": "YES",
                "LM_SKIP_METADATA_EXTRACTION": "YES",
            },
        }],
        "build-settings": {"SDKROOT": "macosx", "ALWAYS_SEARCH_USER_PATHS": "NO"},
    }


def prepare(directory):
    project = directory / f"{NAME}.xcodeproj"
    project.mkdir()
    (project / "project.xcproj").write_text(json.dumps(project_spec(), indent=2))
    sources = directory / "Incomes"
    sources.mkdir()
    copy_integration_sources(sources, "StdioSample.swift")
    shutil.copytree(ROOT / "IncomesLibrary", directory / "IncomesLibrary",
                    ignore=shutil.ignore_patterns(".build", ".swiftpm", ".git", "xcuserdata"))
    return project


def check_identity(info, signed):
    if (info.get("CFBundleIdentifier") != BUNDLE or info.get("CFBundleExecutable") != NAME or
            info.get("CFBundleSupportedPlatforms") != ["MacOSX"] or
            {"CFBundleURLTypes", "UTExportedTypeDeclarations", "CFBundleDocumentTypes"} & info.keys()):
        raise ValueError("Expected only the standalone Mac stdio sample")
    check_signature(signed, BUNDLE, {"com.apple.security.app-sandbox"}, {"com.apple.security.get-task-allow"})


def verified_command(directory):
    app = directory / "BuildData/Build/Products/Debug" / f"{NAME}.app"
    contents = app / "Contents"
    if (contents / "PlugIns").exists():
        raise ValueError("Unexpected embedded extension")
    subprocess.run(["codesign", "--verify", "--strict", "--deep", app], check=True)
    check_identity(plistlib.loads((contents / "Info.plist").read_bytes()), signed_entitlements(app))
    return str(contents / "MacOS" / NAME)


def check_untrusted(executable, environment):
    request = {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {
        "protocolVersion": "2025-11-25", "capabilities": {}, "clientInfo": {"name": "codex", "version": "1"},
    }}
    with subprocess.Popen([executable, "--mcp"], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                          stderr=subprocess.PIPE, text=True, env=environment) as relay:
        try:
            print(json.dumps(request), file=relay.stdin, flush=True)
            # Keep stdin open until rejection. EOF alone can cancel initialization.
            if relay.wait(timeout=10) != 0 or relay.stdout.read():
                raise RuntimeError("Expected a clean rejection of the direct Python client")
        finally:
            if relay.poll() is None:
                relay.kill()
    print("Direct client identifying as Codex rejected.")


def run_codex(home, environment, mode, change_access=None):
    with subprocess.Popen(["codex", "app-server"], cwd=home, env=environment, text=True,
                          stdin=subprocess.PIPE, stdout=subprocess.PIPE) as process:
        try:
            check_codex(process, home, mode, change_access=change_access)
        finally:
            process.stdin.close()
            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                process.kill()


def exercise(directory):
    executable = verified_command(directory)
    run = str(uuid.uuid4())
    with tempfile.TemporaryDirectory() as home:
        environment = {"HOME": home, "CODEX_HOME": home, "PATH": os.environ["PATH"], "TMPDIR": home}
        Path(home, "config.toml").write_text(
            f'[mcp_servers.{SERVER}]\ncommand = {json.dumps(executable)}\nargs = ["--mcp"]\n'
        )
        for mode in ("deny", "temporary", "expire", "allow", "lapse", "resume"):
            with subprocess.Popen([executable, "--host", run, mode], env=environment,
                                  stdin=subprocess.PIPE, stdout=subprocess.PIPE, bufsize=0) as host:
                def expect(event):
                    if not select.select([host.stdout], [], [], 12)[0] or host.stdout.readline().strip() != event:
                        raise RuntimeError(f"Missing host event {event} during {mode}")

                def control(command):
                    host.stdin.write(command + b"\n")
                    expect(b"done")

                try:
                    expect(b"ready")
                    check_untrusted(executable, environment)
                    if mode == "deny":
                        run_codex(home, environment, "catalog")
                        run_codex(home, environment, "declined")
                        expect(b"prompt")
                    elif mode == "temporary":
                        run_codex(home, environment, "native")
                        expect(b"prompt")
                    elif mode == "expire":
                        run_codex(home, environment, "expire", change_access=lambda: control(b"expire"))
                        expect(b"prompt")
                    elif mode == "allow":
                        run_codex(home, environment, "approved")
                        expect(b"prompt")
                        expect(b"ledger")
                    elif mode == "lapse":
                        run_codex(home, environment, "lapse", change_access=lambda: control(b"lapse"))
                    else:
                        run_codex(home, environment, "native", change_access=lambda: control(b"revoke"))
                        run_codex(home, environment, "declined")
                        expect(b"prompt")
                        control(b"disable")
                    host.stdin.write(b"stop\n")
                    if host.wait(timeout=10) or host.stdout.read():
                        raise RuntimeError(f"Unexpected approval or exit during {mode}")
                finally:
                    if host.poll() is None:
                        host.kill()
        print("Discovery, denial, first approval, saved approval after relaunch, revocation and disable passed.")


def main():
    with tempfile.TemporaryDirectory() as temporary:
        directory = Path(temporary).resolve()
        project = prepare(directory)
        build = ["xcodebuild", "-project", project, "-scheme", NAME, "-configuration", "Debug",
                 "-destination", "platform=macOS", "-derivedDataPath", directory / "BuildData"]
        packages = os.environ.get("CI_SWIFT_PACKAGE_DIR")
        if packages:
            build += ["-clonedSourcePackagesDirPath", Path(packages).resolve(), "-skipPackageUpdates",
                      "-disableAutomaticPackageResolution"]
        subprocess.run(build + ["build"], cwd=directory, check=True)
        exercise(directory)


if __name__ == "__main__":
    main()
