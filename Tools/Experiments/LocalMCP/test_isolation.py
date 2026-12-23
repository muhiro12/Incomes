"""Negative checks that never install or launch an app."""

import json
from pathlib import Path
import plistlib
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import Mock, patch

from check import check_actions, public_tools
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
            ("CFBundleIdentifier", "com.muhiro12.Incomes"),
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
            for filename in ("IncomesApp.swift", "IncomesMCPEntry.swift", "IncomesLocalMCPServer.swift"):
                self.assertFalse(list(sources.rglob(filename)))
            self.assertTrue(list(sources.rglob("IncomesMCPSocket.swift")))

    def test_signed_identity_must_match_sample(self):
        signed = {**self.sandbox, "com.apple.developer.team-identifier": "TEAM",
                  "com.apple.application-identifier": "TEAM." + stdio_probe.BUNDLE}
        stdio_probe.check_identity(self.info, signed)
        with self.assertRaises(ValueError):
            stdio_probe.check_identity(self.info, {**signed, "com.apple.application-identifier": "TEAM.other"})

    def test_rejects_embedded_plugins_before_launch(self):
        with TemporaryDirectory() as directory:
            app = Path(directory) / "BuildData/Build/Products/Debug" / f"{stdio_probe.NAME}.app"
            (app / "Contents/PlugIns").mkdir(parents=True)
            with self.assertRaises(ValueError):
                stdio_probe.verified_command(Path(directory))

    def test_http_fixture_dependencies_are_not_in_the_mac_host(self):
        products = [m["product-name"] for m in stdio_probe.project_spec()["targets"][0]["package-product-members"]]
        self.assertIn("MCP", products)
        self.assertFalse(any(name.startswith("NIO") for name in products))

    @patch("stdio_probe.subprocess.Popen")
    def test_negative_connection_requires_clean_exit_and_no_reply(self, popen):
        relay = popen.return_value.__enter__.return_value
        for status, output in ((0, "unexpected reply"), (1, "")):
            relay.wait.return_value = status
            relay.stdout.read.return_value = output
            with self.subTest(status=status), self.assertRaises(RuntimeError):
                stdio_probe.check_untrusted("fixture", {})

    def test_ios_integration_keeps_its_own_entry_point(self):
        with TemporaryDirectory() as directory:
            root = Path(directory)
            prepare(root, integration=True)
            self.assertTrue((root / "Incomes/IntegrationApp.swift").is_file())
            names = [path.name for path in (root / "Incomes").rglob("*.swift")]
            self.assertEqual(len(names), len(set(names)))
            self.assertTrue((root / "Incomes/HTTP/IncomesLocalMCPAccess.swift").is_file())
            self.assertFalse((root / "Incomes/StdioSample.swift").exists())
            self.assertIn("GADApplicationIdentifier", plistlib.loads((root / "Host.plist").read_bytes()))


class RunnerTests(unittest.TestCase):
    def test_catalog_never_calls_tools(self):
        send = Mock()
        tools = public_tools()
        self.assertTrue({"create_item", "update_item", "delete_item"} <= tools)
        check_actions(send, "client", tools, "catalog")
        for name in ("update_items", "delete_items", "import_data", "export_data", "search_items", "search_tags"):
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
