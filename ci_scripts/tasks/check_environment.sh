#!/usr/bin/env bash
set -euo pipefail

script_directory=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$script_directory/../lib/task_utils.sh"

if [[ $# -ne 2 || $1 != --profile || ( $2 != swiftlint && $2 != rules ) ]]; then
  echo "Usage: bash ci_scripts/tasks/check_environment.sh --profile <swiftlint|rules>" >&2
  exit 2
fi

profile=$2
ci_task_enter_repository "${BASH_SOURCE[0]}"
repository_root=$CI_TASK_REPOSITORY_ROOT

failures=()
next_steps=()

ensure_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    failures+=("Missing command: $1")
    next_steps+=("$2")
  fi
}

ensure_command xcodebuild "Install Xcode and ensure xcodebuild is available from the command line."
ensure_command python3 "Install Python 3 to run the repository verification adapters."
if command -v python3 >/dev/null 2>&1 &&
   ! python3 "$repository_root/ci_scripts/lib/project_configuration.py" swiftlint "$repository_root"; then
  failures+=("Incomes.xcodeproj has no readable, unambiguous SwiftLintPlugins dependency.")
  next_steps+=("Restore one supported project configuration with the canonical SwiftLintPlugins dependency.")
fi
if [[ "$profile" == rules ]]; then
  ensure_command rg "Install ripgrep so repository rule checks can scan source files."
fi

if [[ ${#failures[@]} -ne 0 ]]; then
  echo "Environment check failed for profile '$profile'." >&2
  echo "Missing prerequisites:" >&2
  printf -- '- %s\n' "${failures[@]}" >&2
  echo "Next actions:" >&2
  printf -- '- %s\n' "${next_steps[@]}" >&2
  exit 1
fi

echo "Environment check passed for profile '$profile'."
