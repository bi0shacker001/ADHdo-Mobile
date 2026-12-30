#!/usr/bin/env bash
# The CI job `android`: the release APK (development debug key or unsigned
# ADHdo qualification artifact; no key reaches this job), its 64-bit native
# libraries' alignment for 16 KB pages, its
# exported components, the widgets' Kotlin tests and the API-level lint of the
# app's and the in-repo plugins' Kotlin (decision log: Releases).
set -euo pipefail
# shellcheck source=tool/ci/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

setup_flutter
ci_gradle_setup
# An unstable promotion of the ADHdo fork produces an unsigned candidate;
# development and upstream CI retain their normal debug-key qualification.
if [[ "${ADHDO_UNSTABLE_ARTIFACT:-}" == true ]]; then
  (cd "${repo_root}/app" && VIKUNJA_APP_UNSIGNED=true flutter build apk --release \
    --dart-define="SOURCE_CODE_URL=https://github.com/bi0shacker001/ADHdo-Mobile/tree/${GITHUB_SHA}")
  apk="${repo_root}/app/build/app/outputs/flutter-apk/app-release.apk"
  if "$(build_tool apksigner)" verify "$apk"; then
    echo "error: the ADHdo qualification APK unexpectedly has a signature" >&2
    exit 1
  fi
  badging="$("$(build_tool aapt2)" dump badging "$apk")"
  [[ "$badging" == *"package: name='com.oniimediaworks.adhdo'"* ]]
else
  (cd "${repo_root}/app" && flutter build apk --release)
fi
python3 -I "${repo_root}/tool/ci/elf_alignment.py" \
  "${repo_root}/app/build/app/outputs/flutter-apk/app-release.apk" arm64-v8a x86_64
python3 -I "${repo_root}/tool/check_exported_components.py" --self-test
python3 -I "${repo_root}/tool/check_exported_components.py" \
  "${repo_root}/app/build/app/intermediates/merged_manifests/release/processReleaseManifest/AndroidManifest.xml"
# After the build, which writes gradlew, its wrapper jar and local.properties.
(cd "${repo_root}/app/android" && ./gradlew :app:testDebugUnitTest -x compileFlutterBuildDebug)
(cd "${repo_root}/app/android" && ./gradlew -Pvikunja.apiLevelLint=true :app:lintRelease \
  :vikunja_widgets:lintRelease :vikunja_storage_flush:lintRelease :vikunja_action_hold:lintRelease \
  -x compileFlutterBuildRelease)
