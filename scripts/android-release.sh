#!/usr/bin/env bash
# Build the release APK of the Unreal Gold Android app (227k engine) for a tag:
#   scripts/android-release.sh <tag> <version code>      e.g. scripts/android-release.sh v0.1.0
# -> build/release/UnrealGold-<tag>-android-arm64.apk (-android-arm64-x86_64.apk with the x86_64 libraries), signed with the release key (android/app/build.gradle.kts: default
#    ~/.config/unreal227-android/release.jks + release.pass, or UE_RELEASE_KEYSTORE / UE_RELEASE_PASSFILE). Every published APK must
#    carry the same signature and a growing version code (default 1), or Android refuses the update.
# Uses the payload staged in android (scripts/android-libs.sh, then tools/android_payload.py) and
# checks it: every packaged library identical to the staged one, the app's fixed libraries present, no file of OldUnreal's (the app
# downloads the engine on the device), the release key, not debuggable.
set -euo pipefail
GAME_FOLDER="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
repo="$GAME_FOLDER"; [[ "$(basename "$(dirname "$GAME_FOLDER")")" == games && -f "$GAME_FOLDER/../../tools/uepkg.py" ]] && repo="$(cd "$GAME_FOLDER/../.." && pwd)"   # shared part (the root in the flat release repo)
tag="${1:?usage: scripts/android-release.sh <tag> <version code>}"; code="${2:-}"; name="${tag#v}"
[[ "$code" =~ ^[1-9][0-9]*$ ]] || { echo "usage: scripts/android-release.sh <tag> <version code> (the version code: above the published app's; BUILD.md says how to choose it)" >&2; exit 2; }
. "$repo/scripts/android-env.sh"; sdk="$ANDROID_HOME"; jdk="$JAVA_HOME"     # fetch-android-sdk.sh's SDK, else the environment's
bt="$(ls -d "$sdk"/build-tools/* | sort -V | tail -1)"
key="${UE_RELEASE_KEYSTORE:-$HOME/.config/unreal227-android/release.jks}"
[[ "${APK_DEBUG:-0}" == 1 ]] || [[ -f "$key" ]] || "$repo/scripts/android-newkey.sh" "$key" unreal227 "CN=Unreal 227 for Android"     # a clean machine has none: make one (it says what that means)
jnir="$GAME_FOLDER/android/app/src/main/jniLibs"; jni="$jnir/arm64-v8a"
[[ -f "$GAME_FOLDER/android/app/src/main/assets/oldunreal.txt" ]] || { echo "no pinned engine download (assets/oldunreal.txt): run tools/android_payload.py" >&2; exit 1; }
[[ -f "$GAME_FOLDER/android/app/src/main/assets/ue-payload.txt" ]] || { echo "no staged payload: scripts/android-libs.sh, then tools/android_payload.py" >&2; exit 1; }
for need in libld_so.so libc_so_6.so libm_so_6.so libue227exe.so libnabgpu.so libaxopengl.so; do [[ -f "$jni/$need" ]] || { echo "missing $need (scripts/android-libs.sh)" >&2; exit 1; }; done
# every library the payload manifest names must be staged: android-libs.sh empties the folder, so running it after android_payload.py
# leaves the manifest without its engine (published 0.1.7's first APK: 2 MB, the engine could not start, exit code 127)
miss=0; while read -r _ lib _; do [[ -f "$jni/$lib" ]] || { echo "payload library missing: $lib" >&2; miss=$((miss + 1)); }; done < "$GAME_FOLDER/android/app/src/main/assets/ue-payload.txt"
[[ $miss == 0 ]] || { echo "$miss payload libraries are not staged: run tools/android_payload.py again (after android-libs.sh)" >&2; exit 1; }
if [[ -d "$jnir/x86_64" ]]; then      # x86_64 too (ChromeOS on Intel/AMD): ANDROID_ABI=x86_64 android-libs.sh, then android_payload.py --abi x86_64
  x="$jnir/x86_64"; xm="$GAME_FOLDER/android/app/src/main/assets/ue-payload-x86_64.txt"
  [[ -f "$xm" ]] || { echo "jniLibs/x86_64 without ue-payload-x86_64.txt: run android_payload.py --abi x86_64" >&2; exit 1; }
  for need in libld_so.so libc_so_6.so libm_so_6.so libue227exe.so libnabgpu.so libaxopengl.so; do [[ -f "$x/$need" ]] || { echo "missing x86_64 $need (ANDROID_ABI=x86_64 android-libs.sh)" >&2; exit 1; }; done
  miss=0; while read -r _ lib _; do [[ -f "$x/$lib" ]] || { echo "x86_64 payload library missing: $lib" >&2; miss=$((miss + 1)); }; done < "$xm"
  [[ $miss == 0 ]] || { echo "$miss x86_64 payload libraries are not staged: run android_payload.py --abi x86_64 again" >&2; exit 1; }
  # the same engine modules for both ABIs: a jniLibs/x86_64 left from an older build (it would ship silently) lacks the newer ones
  mods() { awk '$1 == "mod" {sub(/-(arm64|amd64)$/, "", $3); print $3}' "$1" | sort; }
  d="$(diff <(mods "${xm%-x86_64.txt}.txt") <(mods "$xm"))" || { echo "the x86_64 payload's modules differ from arm64's (< arm64, > x86_64): stage both from this build, or remove jniLibs/x86_64 for an arm64-only APK" >&2; echo "$d" >&2; exit 1; }
fi

variant=Release; sfx=""; [[ "${APK_DEBUG:-0}" == 1 ]] && { variant=Debug; sfx="-debug"; }      # APK_DEBUG=1: a debug build (debug-signed by Gradle, debuggable)
cd "$GAME_FOLDER/android"
JAVA_HOME="$jdk" ANDROID_HOME="$sdk" GRADLE_USER_HOME="${GRADLE_USER_HOME:-$repo/build/gradle-home}" ./gradlew --no-daemon -q \
  -PueVersionName="$name" -PueVersionCode="$code" clean :app:assemble${variant}
apk="$GAME_FOLDER/android/app/build/outputs/apk/${variant,,}/app-${variant,,}.apk"
# Gradle can keep stale native libraries under reused names: every packaged library must be the staged one
bad=0; n=0
for f in "$jnir"/*/lib*.so; do
  b="$(basename "$f")"; abi="$(basename "$(dirname "$f")")"; n=$((n + 1))
  [[ "$(unzip -p "$apk" "lib/$abi/$b" | md5sum | cut -c1-32)" == "$(md5sum "$f" | cut -c1-32)" ]] || { echo "MISMATCH $b" >&2; bad=$((bad + 1)); }
done
[[ $bad == 0 ]] || { echo "$bad of $n libraries differ in $apk" >&2; exit 1; }
"$repo/scripts/check-no-build-paths.sh" "$apk"
# none of OldUnreal's files: the app downloads the patch on the device (EngineSetup.java). The check needs the archives in third_party
# (they are there: android_payload.py read the engine's dependencies from them)
ouc="$(mktemp -d)"; unzip -q "$apk" -d "$ouc"; OU_CHECK_STRICT=1 "$repo/scripts/check-no-oldunreal.sh" "$ouc" || { rm -rf "$ouc"; echo "$apk carries OldUnreal files" >&2; exit 1; }; rm -rf "$ouc"
# (output captured first: with pipefail, "tool | grep -q" fails when grep stops reading and the tool gets SIGPIPE)
certs="$(JAVA_HOME="$jdk" "$bt/apksigner" verify --print-certs "$apk" 2>/dev/null)"
[[ "${APK_DEBUG:-0}" == 1 ]] || grep -q "Signer #1 certificate DN: CN=Unreal 227 for Android" <<< "$certs" || { echo "$apk is not signed with the release key" >&2; exit 1; }
badging="$("$bt/aapt2" dump badging "$apk")"      # (whole first: grep -q in the pipe ended aapt2 early, and pipefail took that for a failed check)
grep -q "versionName='$name'" <<< "$badging" || { echo "$apk does not have version $name" >&2; exit 1; }
grep -q "versionCode='$code'" <<< "$badging" || { echo "$apk does not have version code $code" >&2; exit 1; }
[[ "${APK_DEBUG:-0}" == 1 ]] || { grep -q "application-debuggable" <<< "$badging" && { echo "$apk is debuggable" >&2; exit 1; }; }
abis=arm64; [[ -d "$jnir/x86_64" ]] && abis=arm64-x86_64
out="$repo/build/release/UnrealGold-$tag-android-$abis$sfx.apk"; mkdir -p "$(dirname "$out")"; cp -f "$apk" "$out"
echo "$(du -h "$out" | cut -f1)  $out  (version $name, code $code, release-signed, $n libraries checked)"
