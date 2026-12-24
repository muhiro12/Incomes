"""Verify the sandbox and signing metadata of the disposable macOS host."""

import plistlib
import subprocess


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
