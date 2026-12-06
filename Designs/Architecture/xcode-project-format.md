# Xcode project configuration format

## Compatibility and scope

Incomes uses `project.xcproj` inside `Incomes.xcodeproj`. Its migration from
`project.pbxproj` did not change application code, deployment targets, SDK
requirements, or stored data. Apple documents reading both formats in Xcode 27
and later; conversion to JSON requires Xcode 27.2 or later.

See [Requirements](../../README.md#requirements) for the release toolchain.

## Repository checks

The [project reader](../../ci_scripts/lib/project_configuration.py) expects
exactly one configuration in the project bundle. It normalizes either format
with Apple's `plutil`. The repository checks follow package ownership and
Frameworks links from each target. A product declaration alone cannot satisfy
a dependency. Shared schemes and Xcode Cloud address the project bundle.

## Conversion and rollback

Start from a clean working tree and retain the previous configuration in Git.
Review conversion in its own commit, after the compatibility adapters pass.
Use Xcode's Project Format control or the converter advertised by the selected
Xcode's `xcodebuild -help`:

```sh
xcodebuild -project Incomes.xcodeproj -convert-project 'Xcode Project'
```

Before committing, compare native target, phase, resource, package, configuration,
and build-setting views with the baseline. Build the app and companion surfaces,
run the shared-library tests, and check the Release archive configuration.

To roll back, revert the isolated conversion commit. This restores the previous
`project.pbxproj` and removes `project.xcproj` together. Keep the compatibility
adapter commit: it supports either format and rejects both being present.
Do not use reverse conversion as an exact restoration of the original file;
Xcode can regenerate internal object identifiers and normalize configuration.

## Local qualification on October 18, 2026

Commit `63c5b1b2` introduced the reader adapters. Reverting the isolated
conversion in `ef81ac3c` restores the original configuration. Xcode 27.1 and
27.2 built the converted project, and the library tests passed on 27.2. The
comparison confirmed target membership and settings. The converter reordered
Frameworks inputs, so membership alone cannot establish original linker order.
Xcode 27.1 was the oldest reader exercised. Periphery was not run.

## Xcode 27.2 RC requalification on October 20, 2026

On source revision `5362f1d8`, Xcode 27.2 RC (`27B48`) validated the project
settings and built the app with its Watch and widget dependencies. Direct
conversion and a round trip on disposable copies reproduced the JSON file
byte for byte. This run covered local builds and tooling checks. The library
test results above apply to the October 18 revision. Signed archives and
Xcode Cloud were outside both checks.

The [full migration and RC results](https://github.com/muhiro12/Incomes/blob/3a0978ab8f9432ccd19c8e5e44be5a84b07929ec/Designs/Architecture/xcode-project-format.md)
include framework ordering, toolchain and package-cache details, and the
checks performed at each revision. For changes after the migration, use the
[current build and test guide](../../README.md#build-and-test).

## References

- [Apple project-format conversion and compatibility](https://developer.apple.com/documentation/xcode/updating-your-xcode-project-configuration-file-format)
- [Xcode 27.2 release notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27_2-release-notes)
