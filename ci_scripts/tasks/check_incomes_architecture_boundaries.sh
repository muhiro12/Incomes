#!/usr/bin/env bash
set -euo pipefail

script_directory=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$script_directory/../lib/task_utils.sh"

ci_task_require_no_arguments "$@"
ci_task_enter_repository "${BASH_SOURCE[0]}"
repository_root=$CI_TASK_REPOSITORY_ROOT

package_manifest="$repository_root/IncomesLibrary/Package.swift"
library_sources="$repository_root/IncomesLibrary/Sources"

forbidden_frameworks=(
  AppIntents
  SwiftUI
  WidgetKit
  WatchConnectivity
  UserNotifications
  StoreKit
  GoogleMobileAds
  GoogleMobileAdsWrapper
  GoogleUserMessagingPlatform
  FoundationModels
  LicenseList
  StoreKitWrapper
  MHUI
)

failures=()

framework_pattern=$(
  IFS='|'
  printf '%s' "${forbidden_frameworks[*]}"
)

source_import_matches=$(
  ci_task_rg \
    --line-number \
    "^(@preconcurrency )?import (${framework_pattern})$" \
    "$library_sources" \
    -g '*.swift'
)

if [[ -n "$source_import_matches" ]]; then
  failures+=("IncomesLibrary/Sources must not import UI or platform-adapter frameworks:
$source_import_matches")
fi

package_reference_matches=$(
  ci_task_rg \
    --line-number \
    "(${framework_pattern})" \
    "$package_manifest"
)

if [[ -n "$package_reference_matches" ]]; then
  failures+=("IncomesLibrary/Package.swift must not depend on UI or platform-adapter packages:
$package_reference_matches")
fi

if [[ ${#failures[@]} -ne 0 ]]; then
  echo "Incomes architecture boundary check failed." >&2

  printf -- '- %s\n' "${failures[@]}" >&2

  exit 1
fi

echo "Incomes architecture boundary check passed."
