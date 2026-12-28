#!/usr/bin/env bash
# Runs every check a change must pass. See ARCHITECTURE.md for the rules.
#
#   ./scripts/check.sh    format, analyze, dependency rules, tests
#
# The rules are the main Radio Madhuban app's, so code can move there as is.
# Exits non-zero if anything fails. Every failure says what is wrong, why it
# matters and how to fix it.

set -u
cd "$(dirname "$0")/.." || exit 2

APP=package:radiomadhuban
failed=0
# Each rule runs at the end of a pipe (a subshell), so failures are counted
# in a file, not a variable.
RULE_LOG=$(mktemp)
trap 'rm -f "$RULE_LOG"' EXIT

step() { printf '\n==> %s\n' "$*"; }

# fail_rule ID "what" "why" "fix" <offending lines on stdin>
fail_rule() {
  local id=$1 what=$2 why=$3 fix=$4 hits
  hits=$(cat)
  [ -z "$hits" ] && return 0
  echo "$id" >>"$RULE_LOG"
  printf '\n✗ %s: %s\n' "$id" "$what"
  printf '%s\n' "$hits" | sed 's/^/    /'
  printf '  Why: %s\n' "$why"
  printf '  Fix: %s\n' "$fix"
}

# imports DIR...: every import/export line under the given folders, as
# "file:line:text". Generated code is skipped.
imports() {
  grep -rnE "^(import|export) " --include='*.dart' "$@" 2>/dev/null |
    grep -v '^lib/l10n/generated/'
}

# --- 1. Format ---------------------------------------------------------------
# Only the project's own Dart files (tracked, or new and not ignored). Not
# "dart format .": Flutter copies plugin sources such as firebase_core into
# the git-ignored build/ios/SourcePackages/, which would fail the check.
step "dart format --set-exit-if-changed (project files)"
git ls-files -z -co --exclude-standard -- '*.dart' |
  while IFS= read -r -d '' f; do [ -f "$f" ] && printf '%s\0' "$f"; done |
  xargs -0 dart format --set-exit-if-changed || {
  failed=1
  echo "✗ Some files were not formatted (dart format just fixed them)."
  echo "  Why: one format everywhere keeps diffs small and reviews easy."
  echo "  Fix: review the changes git now shows, and commit them."
}

# --- 2. Analyze --------------------------------------------------------------
step "flutter analyze"
flutter analyze || {
  failed=1
  echo "✗ flutter analyze found problems (listed above)."
  echo "  Why: analyzer errors and lints catch bugs before they ship."
  echo "  Fix: fix each one at the file:line shown; don't silence the lint."
}

# --- 3. Dependency rules (ARCHITECTURE.md, 'Dependency rules') ---------------
step "Dependency rules"

imports lib | grep -E "package:(just_audio|audio_service|audio_session)/" |
  grep -v '^lib/data/services/audio/' |
  fail_rule R1 "Audio package imported outside lib/data/services/audio/" \
    "Only the audio service may touch the audio packages, so there is one player, one lock-screen state and one place to fake in tests." \
    "Call the player through a repository (e.g. PlayerRepository) from a ViewModel; add any new audio behaviour to RadioAudioService."

imports lib | grep -E "package:(connectivity_plus|shared_preferences|path_provider|firebase_[a-z_]+|cloud_firestore|url_launcher|share_plus|package_info_plus|background_downloader|video_player|http|just_audio|audio_service|audio_session)/" |
  grep -v '^lib/data/services/' |
  fail_rule R2 "Plugin package imported outside lib/data/services/" \
    "Plugins are wrapped by services so the rest of the app can be tested without a device." \
    "Wrap the plugin in a service under lib/data/services/<area>/, reach it through a repository."

imports lib/ui | grep "$APP/data/services/" |
  fail_rule R3 "UI imports a service" \
    "The UI must not bypass repositories; repositories are the single source of truth." \
    "Import the repository in the ViewModel instead, and expose what the View needs from the ViewModel."

imports lib/ui | grep -E '^lib/ui/[^:]*/widgets/' | grep "$APP/data/" |
  fail_rule R4 "A View (ui/**/widgets) imports the data layer" \
    "Views only draw their ViewModel's state; that keeps screens simple and testable with a fake ViewModel." \
    "Move the call into the feature's ViewModel and read the result from there."

imports lib/ui | grep -E '^lib/ui/[^:]*/view_models/' |
  grep -E "package:(flutter/(material|widgets|cupertino|painting|rendering)\.dart|material_ui/|cupertino_ui/|provider/)" |
  fail_rule R5 "A ViewModel imports Flutter UI or provider" \
    "ViewModels hold state and actions only, so they run in plain unit tests and never depend on widgets or BuildContext." \
    "Import only package:flutter/foundation.dart (ChangeNotifier, ValueListenable). Turn state into widgets, colours and text in the View."

imports lib/data lib/domain | grep "$APP/ui/" |
  fail_rule R6 "The data or domain layer imports the UI" \
    "Dependencies point one way: UI → data. A reverse import makes a cycle." \
    "Move the shared type into lib/domain/models/, or pass a callback/value from the ViewModel."

imports lib/domain | grep -E "package:flutter/|$APP/(data|ui|config)/" |
  grep -v 'package:flutter/foundation.dart' |
  fail_rule R7 "lib/domain imports Flutter or another layer" \
    "Domain models are plain Dart that every layer can share." \
    "Keep models free of widgets and plugins; foundation.dart (e.g. @immutable) is the only Flutter import allowed."

imports lib/ui | grep -E "$APP/ui/" | while IFS= read -r line; do
  file=${line%%:*}
  own=$(echo "$file" | cut -d/ -f3)                                  # lib/ui/<own>/...
  used=$(echo "$line" | sed -E "s#.*$APP/ui/([^/]+)/.*#\1#")
  [ "$own" != "$used" ] && [ "$used" != core ] && echo "$line"
done |
  fail_rule R8 "A feature imports another feature's files" \
    "Features stay independent so each can be changed or removed alone." \
    "Move what both need into lib/ui/core/ (widgets, theme), or share it through a repository."

imports lib/data/repositories | grep "$APP/data/repositories/" | while IFS= read -r line; do
  file=${line%%:*}
  target=$(echo "$line" | sed -E "s#.*$APP/(data/repositories/[^']+)'.*#lib/\1#")
  [ "$file" != "$target" ] && echo "$line"
done |
  fail_rule R9 "A repository imports another repository" \
    "Repositories are independent sources of truth; chaining them hides data flow." \
    "Combine repositories in the ViewModel that needs both."

grep -rnE "https?://" --include='*.dart' lib | grep -v '^lib/config/' | grep -v '^lib/l10n/generated/' |
  fail_rule R10 "URL written outside lib/config/" \
    "Every station value (stream, links, IDs) lives in one config file." \
    "Add the value to lib/config/media_config.dart and read it from there."

grep -rnE "Text\(\s*['\"]" --include='*.dart' lib/ui |
  fail_rule R11 "Hard-coded text in a widget" \
    "All user-visible text lives in lib/l10n/app_en.arb so it can be translated later." \
    "Add a key to lib/l10n/app_en.arb and use AppLocalizations.of(context).<key>."

grep -rnE "Navigator\.(of\([^)]*\)\.)?push|MaterialPageRoute" --include='*.dart' lib/ui |
  fail_rule R12 "Screen pushes a route by hand" \
    "All routes live in lib/routing/ so navigation is in one table." \
    "Add the route to lib/routing/ and navigate with it."

grep -rnE "(^|[^A-Za-z0-9_.])(print|debugPrint)\(" --include='*.dart' lib | grep -v '^lib/l10n/generated/' |
  fail_rule LOG "print or debugPrint in lib/" \
    "No logging in release builds; stray prints also leak into device logs." \
    "Log with AppLog (lib/data/services/logging/app_log.dart), which is silent in release builds."

imports lib | grep -E "['\"]dart:developer['\"]" | grep -v '^lib/data/services/logging/' |
  fail_rule LOG "dart:developer imported outside lib/data/services/logging/" \
    "AppLog is the only way to log: it keeps one line format, a readable recent buffer, and silence in release builds." \
    "Use AppLog('<area>').event('<what>', {...}) from lib/data/services/logging/app_log.dart instead of developer.log."

rule_failures=$(wc -l <"$RULE_LOG" | tr -d ' ')
if [ "$rule_failures" -gt 0 ]; then
  failed=1
  printf '\n✗ %d dependency rule(s) broken. See ARCHITECTURE.md, "Dependency rules".\n' "$rule_failures"
else
  echo "✓ All 12 dependency rules pass."
fi

# --- 4. Tests ----------------------------------------------------------------
step "flutter test"
flutter test || {
  failed=1
  echo "✗ Some tests failed (listed above)."
  echo "  Why: tests guard the catalogue rules and screens."
  echo "  Fix: fix the code, or the test if the requirement really changed."
}

echo
if [ "$failed" -ne 0 ]; then
  echo "✗ check.sh FAILED"
  exit 1
fi
echo "✓ check.sh passed"
