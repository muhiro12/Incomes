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

from check import SERVER, check_codex, public_tools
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
    return [str(contents / "MacOS" / NAME), "--stdio", str(uuid.uuid4())]


def check_transport(command, environment, *, saved):
    # Inspect stderr separately. A listing or a rejected request must not initialize SwiftData.
    init = {"method": "initialize", "id": 1, "params": {
        "protocolVersion": "2025-11-25", "capabilities": {}, "clientInfo": {"name": "codex", "version": "1"},
    }}

    def exchange(calls):
        requests = [init, {"method": "notifications/initialized"}, {"method": "tools/list", "id": 2}]
        requests.extend({"method": "tools/call", "id": index, "params": {"name": tool, "arguments": args}}
                        for index, (tool, args) in enumerate(calls, start=3))
        replies = {}
        with subprocess.Popen(command, env=environment, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                              stderr=subprocess.PIPE, text=True) as host:
            try:
                for request in requests:
                    print(json.dumps({"jsonrpc": "2.0", **request}), file=host.stdin, flush=True)
                    if "id" not in request:
                        continue
                    if not select.select([host.stdout], [], [], 10)[0]:
                        raise TimeoutError(f"No response to {request['method']}")
                    reply = json.loads(host.stdout.readline())
                    if reply.get("id") != request["id"]:
                        raise RuntimeError(f"Unexpected response to {request['method']}")
                    replies[reply["id"]] = reply
                # The SDK can cancel outstanding requests when input ends.
                extra, diagnostics = host.communicate(timeout=5)
                if host.returncode != 0 or extra:
                    raise RuntimeError("Unexpected output or exit after EOF")
            finally:
                if host.poll() is None:
                    host.kill()
        if "Incomes sample opened" in diagnostics:
            raise RuntimeError("Unexpected sample store initialization")
        tools = {tool["name"]: tool["annotations"] for tool in replies[2]["result"]["tools"]}
        if set(tools) != public_tools():
            raise RuntimeError("Unexpected stdio catalog")
        for name, read_only, destructive in (
            ("get_ledger_balance", True, None),
            ("create_item", False, False),
            ("rename_ledger", False, True),
            ("show_items", False, False),
        ):
            hints = tools[name]
            if hints["readOnlyHint"] != read_only or (
                destructive is not None and hints["destructiveHint"] != destructive
            ):
                raise RuntimeError(f"Unexpected annotations for {name}")
        return replies

    item = {"date": "2026-04-03", "income": "1", "outgo": "0", "category": "Test", "content": "Denied"}
    denied = exchange([
        ("create_item", item), ("delete_item", {}), ("export_data", {}), ("get_all_items_count", {}),
    ])
    if [denied[index]["error"]["code"] for index in (3, 4, 5)] != [-32600, -32602, -32602]:
        raise RuntimeError("Expected a blocked sample write and two unregistered tools")
    reason = "Different parent signature." if saved else "No sample approval."
    if denied[6]["error"]["code"] != -32600 or reason not in denied[6]["error"]["message"]:
        raise RuntimeError("Unexpected approval state for the client claiming to be Codex")
    print(f"Direct client identifying as Codex denied before opening a store (saved grant: {saved}).")


def exercise(directory):
    command = verified_command(directory)
    with tempfile.TemporaryDirectory() as home:
        environment = {"HOME": home, "CODEX_HOME": home, "PATH": os.environ["PATH"], "TMPDIR": home}
        Path(home, "config.toml").write_text(
            f'[mcp_servers.{SERVER}]\ncommand = {json.dumps(command[0])}\nargs = {json.dumps(command[1:])}\n'
        )
        for saved in (False, True):
            check_transport(command, environment, saved=saved)
            with subprocess.Popen(["codex", "app-server"], cwd=home, env=environment, text=True,
                                  stdin=subprocess.PIPE, stdout=subprocess.PIPE) as process:
                try:
                    check_codex(process, home, "native")
                finally:
                    process.stdin.close()
                    try:
                        process.wait(timeout=5)
                    except subprocess.TimeoutExpired:
                        process.kill()
        print("Two fresh Codex clients used the same configuration without a bearer token.")
        check_transport(command, environment, saved=False)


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
