#!/usr/bin/env python3
"""Prepare a disposable Debug copy of the Incomes iOS target for Designed for iPad."""

import json
from pathlib import Path
import plistlib
import secrets
import shutil
import subprocess
import xml.etree.ElementTree as ET


HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
PROJECT = ROOT / "Incomes.xcodeproj"
NAME = "IncomesMCPSample"
BUNDLE = f"com.example.{NAME}"
SCHEMES = Path("xcshareddata/xcschemes")
TESTS = NAME + "Tests"
TEST_ID = "D518407CC61A44C4A82B10D2"


def sample_project(integration=False):
    raw = subprocess.check_output(["plutil", "-convert", "json", "-o", "-", PROJECT / "project.xcproj"])
    original = json.loads(raw)
    target, = [item for item in original["targets"] if item["name"] == "Incomes"]
    settings = target["build-settings"]
    products = {"IncomesLibrary", "MCP", "NIOCore", "NIOHTTP1", "NIOPosix"}
    if integration:
        products.update({"MHDesign", "MHPlatform"})
    members = [m for m in target["package-product-members"] if m["product-name"] in products]
    # The original HTTP transport and NIO dependencies now live only in this experiment.
    original["packages"].append({"kind": "remote", "repository": "https://github.com/apple/swift-nio.git",
                                 "version": {"up-to-next-major-version": "2.65.0"}})
    members.extend({"package": "swift-nio", "product-name": name, "build-phase": {"build-phase": "frameworks"}}
                   for name in ("NIOCore", "NIOHTTP1", "NIOPosix"))
    for member in members:
        member["build-phase"].pop("platforms", None)
    if {m["product-name"] for m in members} != products:
        raise ValueError("Check the sample's package products against Incomes")
    common = {
        **{key: settings[key] for key in (
            "IPHONEOS_DEPLOYMENT_TARGET", "TARGETED_DEVICE_FAMILY", "SWIFT_VERSION",
        )},
        "CODE_SIGN_STYLE": "Automatic",
        "DEVELOPMENT_TEAM": original["build-settings"]["DEVELOPMENT_TEAM"],
        "GENERATE_INFOPLIST_FILE": "YES",
        "SUPPORTED_PLATFORMS": "iphoneos",
        "SUPPORTS_MACCATALYST": "NO",
        "SDKROOT": "iphoneos",
        "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG",
        "SWIFT_OPTIMIZATION_LEVEL": "-Onone",
        "LM_SKIP_METADATA_EXTRACTION": "YES",
    }
    project = {
        "configurations": ["Debug"],
        "default-configuration": "Debug",
        "localizations": original["localizations"],
        "packages": [p for p in original["packages"] if p.get("path") == "IncomesLibrary"
                     or Path(p.get("repository", "")).stem in {"swift-sdk", "swift-nio"}],
        "files": [
            {"path": "IncomesLibrary"},
            {"kind": "folder", "path": "Incomes", "target-membership": [NAME]},
            {"kind": "folder", "path": "Tests", "target-membership": [TESTS]},
            {"kind": "group", "name": "Products", "children": [
                {"path": f"<PRODUCTS>/{NAME}.app", "type": "wrapper.application", "index": False,
                 "id": "ADCF36A624A1D0F40011D6F5"},
                {"path": f"<PRODUCTS>/{TESTS}.xctest", "type": "wrapper.cfbundle", "index": False,
                 "id": "D518407CC61A44C4A82B10D3"},
            ]},
        ],
        "targets": [{
            "id": target["id"],
            "name": NAME,
            "product": f"Products/{NAME}.app",
            "product-type": "application",
            "build-phases": ["compile-sources", "frameworks", "resources"],
            "package-product-members": members,
            "build-settings": {
                **common,
                "SWIFT_APPROACHABLE_CONCURRENCY": settings["SWIFT_APPROACHABLE_CONCURRENCY"],
                "SWIFT_DEFAULT_ACTOR_ISOLATION": settings["SWIFT_DEFAULT_ACTOR_ISOLATION"],
                **{key: settings[key + "[sdk=iphone*]"] for key in (
                    "INFOPLIST_KEY_UISupportedInterfaceOrientations",
                    "INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad",
                )},
                "PRODUCT_NAME": NAME,
                "PRODUCT_BUNDLE_IDENTIFIER": BUNDLE,
                "INFOPLIST_KEY_CFBundleDisplayName": "Incomes MCP Sample",
                "INFOPLIST_KEY_UIApplicationSceneManifest_Generation": "YES",
                "INFOPLIST_KEY_UILaunchScreen_Generation": "YES",
                "MARKETING_VERSION": "0.1",
                "CURRENT_PROJECT_VERSION": "1",
            },
        }, {
            "name": TESTS,
            "id": TEST_ID,
            "product": f"Products/{TESTS}.xctest",
            "product-type": "bundle.unit-test",
            "test-host-target": NAME,
            "dependencies": [NAME],
            "build-phases": ["compile-sources", "frameworks", "resources"],
            "build-settings": {
                **common,
                "PRODUCT_BUNDLE_IDENTIFIER": BUNDLE + "Tests",
                "PRODUCT_NAME": TESTS,
                "BUNDLE_LOADER": "$(TEST_HOST)",
                "TEST_HOST": f"$(BUILT_PRODUCTS_DIR)/{NAME}.app/{NAME}",
            },
        }],
        "build-settings": {"SDKROOT": "iphoneos", "ALWAYS_SEARCH_USER_PATHS": "NO"},
    }


    if integration:
        app, tests = project["targets"]
        project["packages"] = original["packages"]
        app["build-settings"].update({
            "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "",
            "ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS": "YES",
            "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
            "INFOPLIST_FILE": "Host.plist",
        })
        tests["build-settings"]["OTHER_LDFLAGS"] = "-weak_framework MarketplaceKit"
    return project


def copy_integration_sources(sources, entry):
    # Only the test host initializes the in-memory store and registers dependencies.
    excluded = ["IncomesApp.swift", "IncomesMCPEntry.swift"]
    if entry == "IntegrationApp.swift":
        excluded.append("IncomesLocalMCPAccess.swift")
    shutil.copytree(ROOT / "Incomes/Sources", sources / "Sources", ignore=shutil.ignore_patterns(*excluded))
    shutil.copytree(ROOT / "Incomes/Resources/Assets.xcassets", sources / "Assets.xcassets")
    shutil.copyfile(HERE / entry, sources / entry)
    # A disposable version cannot satisfy the product's remote minimum-version check.
    config, = sources.rglob("IncomesRemoteUpdateConfiguration.swift")
    declaration = "RemoteUpdateOperations = makeOperations()"
    text = config.read_text()
    if text.count(declaration) != 1:
        raise ValueError("Update the offline integration fixture")
    config.write_text(text.replace(declaration, "RemoteUpdateOperations = .init()"))


def prepare(directory, integration=False):
    project = directory / f"{NAME}.xcodeproj"
    (project / SCHEMES).mkdir(parents=True)
    (project / "project.xcproj").write_text(json.dumps(sample_project(integration), indent=2))
    sources = directory / "Incomes"
    sources.mkdir()
    if integration:
        copy_integration_sources(sources, "IntegrationApp.swift")
        shutil.copytree(HERE / "HTTP", sources / "HTTP")
        # The ads dependency checks for an application ID at load time. Use its test ID.
        (directory / "Host.plist").write_bytes(plistlib.dumps({
            "GADApplicationIdentifier": "ca-app-pub-3940256099942544~1458002511",
        }))
    else:
        for filename in ("IncomesLocalMCPServer.swift",
                         "IncomesLocalMCPHTTPHandler.swift",
                         "IncomesLocalMCPSessions.swift"):
            shutil.copyfile(HERE / "HTTP" / filename, sources / filename)
        shutil.copyfile(ROOT / "Incomes/Sources/App/IncomesLibrary.swift", sources / "IncomesLibrary.swift")
        shutil.copyfile(HERE / "IncomesLocalMCPProbe.swift", sources / "IncomesLocalMCPProbe.swift")
        shutil.copyfile(HERE / "SampleApp.swift", sources / "SampleApp.swift")
    (directory / "Tests").mkdir()
    shutil.copyfile(HERE / "SampleTests.swift", directory / "Tests/SampleTests.swift")
    shutil.copytree(ROOT / "IncomesLibrary", directory / "IncomesLibrary",
                    ignore=shutil.ignore_patterns(".build", ".swiftpm", ".git", "xcuserdata"))

    token = secrets.token_hex(32)
    scheme = ET.parse(PROJECT / SCHEMES / "Incomes.xcscheme")
    for ref in scheme.iter("BuildableReference"):
        ref.set("BlueprintName", NAME)
        ref.set("BuildableName", f"{NAME}.app")
        ref.set("ReferencedContainer", f"container:{project.name}")
    launch = scheme.find("LaunchAction")
    test = ET.SubElement(scheme.find("TestAction/Testables"), "TestableReference",
                         skipped="NO", parallelizable="NO")
    ET.SubElement(test, "BuildableReference", BuildableIdentifier="primary",
                  BlueprintIdentifier=TEST_ID, BuildableName=f"{TESTS}.xctest",
                  BlueprintName=TESTS, ReferencedContainer=f"container:{project.name}")
    ET.SubElement(ET.SubElement(launch, "CommandLineArguments"), "CommandLineArgument",
                  argument="--incomes-local-mcp-probe", isEnabled="YES")
    ET.SubElement(ET.SubElement(launch, "EnvironmentVariables"), "EnvironmentVariable",
                  key="INCOMES_MCP_TOKEN", value=token, isEnabled="YES")
    scheme.write(project / SCHEMES / f"{NAME}.xcscheme", encoding="UTF-8", xml_declaration=True)
    return token
