#!/usr/bin/env bash

ci_swiftlint_resolve_binary() {
  local repository_root=$1
  local shared_directory=${CI_SHARED_DIR:-$repository_root/.build/ci/shared}
  local cache_directory=${CI_CACHE_DIR:-${AI_RUN_CACHE_ROOT:-$shared_directory/cache}}
  local source_packages=${CI_SWIFT_PACKAGE_DIR:-$cache_directory/source_packages}
  local derived_data=${CI_DERIVED_DATA_DIR:-$shared_directory/DerivedData}
  local -a selector=(python3 "$repository_root/ci_scripts/lib/swiftlint_binary.py"
                     "$repository_root" "$source_packages" "$derived_data/SourcePackages")
  local status
  if "${selector[@]}"; then
    return 0
  else
    status=$?
    if [[ $status -ne 1 ]]; then
      return "$status"
    fi
  fi

  local local_home_directory="$shared_directory/home"
  local temporary_directory="$shared_directory/tmp"
  local package_cache="$cache_directory/package"
  local swiftpm_cache="$cache_directory/swiftpm/cache"
  local swiftpm_config="$cache_directory/swiftpm/config"
  mkdir -p "$derived_data" "$source_packages" "$package_cache" "$swiftpm_cache" "$swiftpm_config" \
    "$temporary_directory" "$local_home_directory/Library/"{Caches,Developer,Logs} || return $?

  if ! command -v xcodebuild >/dev/null 2>&1; then
    echo "xcodebuild command not found while resolving the project-managed SwiftLint binary." >&2
    return 1
  fi

  local resolve_output
  echo "Resolving project-managed SwiftLint binary..." >&2
  resolve_output=$(HOME="$local_home_directory" TMPDIR="$temporary_directory" \
    XDG_CACHE_HOME="$cache_directory" SWIFTPM_CACHE_PATH="$swiftpm_cache" SWIFTPM_CONFIG_PATH="$swiftpm_config" \
    xcodebuild -resolvePackageDependencies -project "$repository_root/Incomes.xcodeproj" \
      -clonedSourcePackagesDirPath "$source_packages" -packageCachePath "$package_cache" \
      -skipPackagePluginValidation 2>&1) || {
    status=$?
    printf '%s\n' "$resolve_output" >&2
    return "$status"
  }

  if "${selector[@]}"; then
    return 0
  else
    status=$?
  fi
  if [[ $status -eq 1 ]]; then
    echo "Could not locate the project-managed SwiftLint binary after resolving package dependencies." >&2
  fi
  return "$status"
}

ci_swiftlint_run() (
  local repository_root=$1
  local mode=$2
  local empty_message
  local start_message
  local finish_message
  local binary
  local -a flags
  local -a swift_files=()

  case "$mode" in
    format)
      flags=(--fix --format)
      empty_message="No Swift files found to format."
      start_message="Formatting Swift files with SwiftLint..."
      finish_message="Finished formatting Swift files."
      ;;
    lint)
      flags=(--strict)
      empty_message="No Swift files found to lint."
      start_message="Linting Swift files with SwiftLint..."
      finish_message="Finished linting Swift files."
      ;;
    *)
      echo "Unknown SwiftLint mode: $mode" >&2
      return 2
      ;;
  esac

  # Finish both Git queries before autofix can modify any files.
  local file_list
  file_list=$(mktemp "${TMPDIR:-/tmp}/swiftlint-files.XXXXXX") || return $?
  trap 'rm -f "$file_list"' EXIT
  git ls-files -z -- '*.swift' >"$file_list" || return $?
  git ls-files -z --others --exclude-standard -- '*.swift' >>"$file_list" || return $?

  while IFS= read -r -d '' file; do
    swift_files+=("$file")
  done < "$file_list"

  if [[ ${#swift_files[@]} -eq 0 ]]; then
    echo "$empty_message"
    return 0
  fi

  binary=$(ci_swiftlint_resolve_binary "$repository_root") || return $?

  echo "$start_message"
  "$binary" lint --quiet --no-cache "${flags[@]}" "${swift_files[@]}" || return $?
  echo "$finish_message"
)
