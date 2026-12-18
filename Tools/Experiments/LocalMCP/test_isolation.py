"""Negative checks that never install or launch an app."""

import json
from pathlib import Path
import plistlib
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import Mock, patch

from check import check_actions, public_tools
from native import APP_ID, DEBUG_CAPABILITIES, REQUIRED, check_native, verified_executable
from prepare import BUNDLE, NAME, prepare, sample_project
from run import finish, listeners
import stdio_probe
from verify import check


class IsolationTests(unittest.TestCase):
    def setUp(self):
        self.info = {
            "CFBundleIdentifier": BUNDLE,
            "CFBundleExecutable": NAME,
            "CFBundleSupportedPlatforms": ["iPhoneOS"],
        }
        self.signed = {
            "application-identifier": f"TEAM.{BUNDLE}",
            "com.apple.developer.team-identifier": "TEAM",
            "get-task-allow": True,
        }

    def test_isolated_identity(self):
        check(self.info, self.signed)

    def test_rejects_normal_application_and_shared_registrations(self):
        for key, value in (
            ("CFBundleIdentifier", "com.muhiro12.Incomes"),
            ("CFBundleSupportedPlatforms", ["MacOSX"]),
            ("CFBundleURLTypes", [{}]),
            ("UTExportedTypeDeclarations", [{}]),
            ("UIBackgroundModes", ["remote-notification"]),
        ):
            with self.subTest(key=key), self.assertRaises(ValueError):
                check({**self.info, key: value}, self.signed)

    def test_rejects_unexpected_signed_capabilities(self):
        for key, value in (
            ("application-identifier", "TEAM.com.muhiro12.Incomes"),
            ("get-task-allow", False),
            ("com.apple.security.application-groups", ["group.com.muhiro12.Incomes"]),
            ("com.apple.developer.icloud-container-identifiers", ["iCloud.com.muhiro12.Incomes"]),
            ("keychain-access-groups", ["TEAM.com.muhiro12.Incomes"]),
        ):
            with self.subTest(key=key), self.assertRaises(ValueError):
                check(self.info, {**self.signed, key: value})

    def test_no_extension_or_production_entitlements_in_generated_target(self):
        project = sample_project()
        self.assertEqual(project["configurations"], ["Debug"])
        app, tests = project["targets"]
        self.assertEqual(tests["test-host-target"], NAME)
        settings = app["build-settings"]
        self.assertNotEqual(settings["PRODUCT_BUNDLE_IDENTIFIER"], "com.muhiro12.Incomes")
        self.assertNotIn("CODE_SIGN_ENTITLEMENTS", settings)
        self.assertNotIn("INFOPLIST_FILE", settings)
        self.assertEqual(settings["SUPPORTS_MACCATALYST"], "NO")
        self.assertEqual(settings["SUPPORTED_PLATFORMS"], "iphoneos")
        for member in app["package-product-members"]:
            self.assertNotIn("platforms", member["build-phase"])


class NativeIsolationTests(unittest.TestCase):
    info = {
        "CFBundleIdentifier": APP_ID,
        "CFBundleDisplayName": "Incomes (Debug)",
        "IncomesDevelopmentPreferencesSuite": "Incomes.Development",
        "CFBundleExecutable": "Incomes",
        "CFBundleSupportedPlatforms": ["MacOSX"],
    }
    signed = dict.fromkeys(REQUIRED, True)

    def test_debug_identity(self):
        check_native(self.info, self.signed)

    @patch("native.subprocess.run")
    @patch("native.signed_entitlements")
    def test_probe_also_requires_isolated_widgets(self, entitlements, _verify):
        with TemporaryDirectory() as directory:
            app = Path(directory) / "Incomes.app"
            contents = app / "Contents"
            (contents / "PlugIns" / "Widgets.appex").mkdir(parents=True)
            (contents / "Info.plist").write_bytes(plistlib.dumps(self.info))
            widget = dict.fromkeys(DEBUG_CAPABILITIES, True)
            entitlements.side_effect = [self.signed, widget]
            verified_executable(app)
            widget["com.apple.security.application-groups"] = ["group.com.muhiro12.Incomes"]
            entitlements.side_effect = [self.signed, widget]
            with self.assertRaises(ValueError):
                verified_executable(app)

    def test_rejects_production_and_shared_registrations(self):
        for key, value in (
            ("CFBundleIdentifier", "other"),
            ("CFBundleDisplayName", "Incomes"),
            ("IncomesDevelopmentPreferencesSuite", "other"),
            ("CFBundleSupportedPlatforms", ["iPhoneOS"]),
            ("CFBundleURLTypes", [{}]),
            ("UTExportedTypeDeclarations", [{}]),
        ):
            with self.subTest(key=key), self.assertRaises(ValueError):
                check_native({**self.info, key: value}, self.signed)

    def test_requires_isolation_in_the_signature(self):
        for key in REQUIRED:
            with self.subTest(key=key), self.assertRaises(ValueError):
                check_native(self.info, {**self.signed, key: False})
        for key in ("com.apple.security.application-groups",
                    "com.apple.developer.icloud-container-identifiers",
                    "com.apple.developer.icloud-services",
                    "com.apple.application-identifier", "keychain-access-groups"):
            with self.subTest(key=key), self.assertRaises(ValueError):
                check_native(self.info, {**self.signed, key: ["shared"]})


class StdioIsolationTests(unittest.TestCase):
    info = {
        "CFBundleIdentifier": stdio_probe.BUNDLE,
        "CFBundleExecutable": stdio_probe.NAME,
        "CFBundleSupportedPlatforms": ["MacOSX"],
    }
    sandbox = {"com.apple.security.app-sandbox": True}

    def test_standalone_host_only(self):
        stdio_probe.check_identity(self.info, self.sandbox)
        for key, value in (
            ("CFBundleIdentifier", APP_ID),
            ("CFBundleExecutable", "Incomes"),
            ("CFBundleSupportedPlatforms", ["iPhoneOS"]),
            ("CFBundleURLTypes", [{}]),
            ("CFBundleDocumentTypes", [{}]),
        ):
            with self.subTest(key=key), self.assertRaises(ValueError):
                stdio_probe.check_identity({**self.info, key: value}, self.sandbox)

    def test_requires_sandbox_without_shared_data_or_network(self):
        with self.assertRaises(ValueError):
            stdio_probe.check_identity(self.info, {})
        for key in ("com.apple.security.application-groups", "com.apple.developer.icloud-services",
                    "com.apple.developer.icloud-container-identifiers", "keychain-access-groups",
                    "com.apple.security.network.server", "com.apple.security.network.client"):
            with self.subTest(key=key), self.assertRaises(ValueError):
                stdio_probe.check_identity(self.info, {**self.sandbox, key: True})

    def test_disposable_target_has_no_regular_entry_point(self):
        with TemporaryDirectory() as directory:
            project = stdio_probe.prepare(Path(directory))
            app, = json.loads((project / "project.xcproj").read_text())["targets"]
            self.assertEqual(app["build-settings"]["PRODUCT_BUNDLE_IDENTIFIER"], stdio_probe.BUNDLE)
            self.assertNotIn("CODE_SIGN_ENTITLEMENTS", app["build-settings"])
            sources = project.parent / "Incomes"
            self.assertTrue((sources / "StdioSample.swift").is_file())
            self.assertFalse(list(sources.rglob("IncomesApp.swift")))

    def test_ios_integration_keeps_its_own_entry_point(self):
        with TemporaryDirectory() as directory:
            root = Path(directory)
            prepare(root, integration=True)
            self.assertTrue((root / "Incomes/IntegrationApp.swift").is_file())
            self.assertFalse((root / "Incomes/StdioSample.swift").exists())
            self.assertIn("GADApplicationIdentifier", plistlib.loads((root / "Host.plist").read_bytes()))


class RunnerTests(unittest.TestCase):
    def test_catalog_never_calls_tools(self):
        send = Mock()
        tools = public_tools()
        self.assertIn("create_item", tools)
        check_actions(send, "client", tools, "catalog")
        for name in ("update_item", "delete_item", "import_data", "export_data", "search_items", "search_tags"):
            with self.subTest(name=name), self.assertRaises(RuntimeError):
                check_actions(send, "client", tools | {name}, "catalog")
        send.assert_not_called()

    @patch("run.subprocess.run")
    def test_listener_identity_ignores_only_descriptor_fields(self, inspect):
        inspect.return_value = Mock(returncode=0, stderr="", stdout="p12\nf20\nn127.0.0.1:18765\n")
        self.assertEqual(listeners(), ["p12", "n127.0.0.1:18765"])

    @patch("run.listeners", return_value=[])
    def test_failed_check_waits_for_its_host_before_checking_port(self, inspect):
        process = Mock()
        process.poll.return_value = None
        finish(process)
        process.terminate.assert_called_once()
        process.wait.assert_called_once()
        inspect.assert_called_once()

    @patch("run.time.monotonic", side_effect=[0, 6])
    @patch("run.listeners", return_value=["p42", "n127.0.0.1:18765"])
    def test_reports_busy_port_without_stopping_other_processes(self, inspect, clock):
        process = Mock()
        process.poll.return_value = 1
        with self.assertRaisesRegex(RuntimeError, "still occupied"):
            finish(process)
        process.terminate.assert_not_called()
        process.kill.assert_not_called()


if __name__ == "__main__":
    unittest.main()
