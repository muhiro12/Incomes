#!/usr/bin/env bash
set -euo pipefail

script_directory=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$script_directory/../lib/task_utils.sh"

ci_task_require_no_arguments "$@"
ci_task_enter_repository "${BASH_SOURCE[0]}"
repository_root=$CI_TASK_REPOSITORY_ROOT

surface_sources=(
  "$repository_root/Incomes/Sources"
  "$repository_root/Watch/Sources"
  "$repository_root/Widgets/Sources"
)

forbidden_collaborators=(
  SummaryCalculator
  BalanceCalculator
  CategoryChartSummaryCalculator
  MonthlySummaryDateSupport
  MonthlySummaryNarrativeBuilder
  MonthlySummaryNarrativeContextLoader
  ItemFormInferencePromptBuilder
  ItemFormInferenceIdentifier
  ItemFormSaveDecision
  ItemRepeatCountLimits
  ItemSampleDataSeeder
  RepeatMonthSelectionParser
  LocaleLanguageCodeSupport
  RepeatMonthSelectionRules
  UpcomingPaymentPlanner
  UpcomingPaymentNotificationPresentationBuilder
  SearchResultSectionBuilder
  WidgetEntryFactory
  YearMonthComponentRules
  WatchSyncService
  SettingsStatusLoader
  SubscriptionStateCalculator
  TagTextSupport
  DataMaintenance
  ItemRelativeQueryCoordinator
  ItemSearchPredicateBuilder
  YearlyItemDuplicationPresentationBuilder
  YearlyDuplicationAutomationCoordinator
  MainNavigationStateLoader
  MainNavigationRouteExecutor
  IncomesContextMenuLinkBuilder
  CategoryNameSupport
  ErrorMessageSupport
  VersionComparator
)

failures=()

collaborator_pattern=$(
  IFS='|'
  printf '%s' "${forbidden_collaborators[*]}"
)

collaborator_matches=$(
  ci_task_rg \
    --line-number \
    "\\b(${collaborator_pattern})\\b" \
    "${surface_sources[@]}" \
    -g '*.swift'
)

if [[ -n "$collaborator_matches" ]]; then
  failures+=("Delivery surfaces must call public *Operations for business use cases:
$collaborator_matches")
fi

direct_persistence_matches=$(
  ci_task_rg \
    --line-number \
    "\bcontext\.fetch(First|Count)?\(" \
    "${surface_sources[@]}" \
    -g '*.swift'
)

if [[ -n "$direct_persistence_matches" ]]; then
  failures+=("Delivery surfaces must use public *Operations instead of direct ModelContext fetches:
$direct_persistence_matches")
fi

public_collaborator_declarations=$(
  ci_task_rg \
    --line-number \
    "^[[:space:]]*(public|open)[[:space:]]+(final[[:space:]]+class|class|struct|enum|actor)[[:space:]]+(${collaborator_pattern})\\b" \
    "$repository_root/IncomesLibrary/Sources" \
    -g '*.swift'
)

if [[ -n "$public_collaborator_declarations" ]]; then
  failures+=("Business collaborators must remain internal implementation details:
$public_collaborator_declarations")
fi

if [[ ${#failures[@]} -ne 0 ]]; then
  echo "Operations boundary check failed." >&2

  printf -- '- %s\n' "${failures[@]}" >&2

  exit 1
fi

echo "Operations boundary check passed."
