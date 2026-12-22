#!/usr/bin/env bash
# Checks AlarmState.kt, the rules of when an alert appears on Android. The app
# has no test library for Kotlin, so this compiles them alone, with the compiler
# that Gradle downloaded for the app: build it for Android once before.
set -euo pipefail
cd "$(dirname "$0")"

version=$(sed -n 's/.*kotlin.android") version "\([^"]*\)".*/\1/p' ../../android/settings.gradle.kts)
modules="${GRADLE_USER_HOME:-$HOME/.gradle}/caches/modules-2/files-2.1"
jar() { find "$modules" -name "$1" -print -quit; }
stdlib=$(jar "kotlin-stdlib-$version.jar")
compiler="$(jar "kotlin-compiler-embeddable-$version.jar"):$stdlib"
compiler+=":$(jar "kotlin-script-runtime-$version.jar"):$(jar "kotlin-daemon-embeddable-$version.jar")"
compiler+=":$(jar 'annotations-13.0.jar'):$(jar 'kotlinx-coroutines-core-jvm-1.8.*.jar')"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
for zone in America/New_York America/Monterrey America/St_Johns Europe/Berlin \
  Europe/Dublin Australia/Sydney Australia/Lord_Howe Asia/Kolkata; do
  mkdir -p "$work/zones/$(dirname "$zone")"
  TZ=$zone dart run local_times.dart > "$work/zones/$zone"
done
java -cp "$compiler" org.jetbrains.kotlin.cli.jvm.K2JVMCompiler \
  -no-stdlib -no-reflect -cp "$stdlib" -d "$work/classes" \
  ../../android/app/src/main/kotlin/dev/elpatron/app/AlarmState.kt checks.kt
java -cp "$work/classes:$stdlib" ChecksKt "$work/zones"
