#!/usr/bin/env bash
# Unreal Gold (OldUnreal 227k with the real gamers' additions): launcher of the Linux release zips (scripts/package-desktop.sh).
# Double-click "Unreal Gold.desktop" (or this script), or run it from a terminal:
#   ./UnrealGold.sh [--renderer=soft|gl|xgl|xglex] [map or URL] [engine options]        e.g. ./UnrealGold.sh Vortex2   ./UnrealGold.sh -log
# --renderer=soft: the software renderer, xgl: XOpenGL, xglex: XOpenGL EX (XOpenGLDrvEX: XOpenGL with per-pixel lighting), gl: OpenGL where the package has it (ARM64, its default), else XOpenGL (kept in the
# settings, as Options > Preferences > Video does).
# It picks the engine for this computer (System64: x86-64, SystemARM64: ARM64, System: 32-bit x86), checks that Unreal Gold's own
# files were copied into this folder, and starts the engine with -NoForceSDLDrv: without it 227's Linux engine replaces the software
# renderer (SoftDrv) with OpenGL and saves that. What the switch would otherwise correct is corrected here, in the settings file
# the engine keeps beside itself (<engine folder>/UnrealLinux.ini): a Windows viewport or audio device, a renderer this engine lacks.
# An HD texture pack in HDTextures/ beside Maps and Textures (docs/HD_TEXTURES.md; the full packages of
# scripts/make-full-packages.sh have one) is named in those settings at every start, and taken out again when the folder is gone:
# the lines scripts/hd-install.sh writes.
set -uo pipefail
root="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"

say() {   # a message the player sees whether the game was started from a terminal or by double-clicking
  echo "$1" >&2
  [[ -t 2 ]] && return 0
  if command -v zenity >/dev/null 2>&1; then zenity --error --title="Unreal Gold" --no-wrap --text="$1" 2>/dev/null
  elif command -v kdialog >/dev/null 2>&1; then kdialog --title "Unreal Gold" --error "$1" 2>/dev/null
  elif command -v xmessage >/dev/null 2>&1; then xmessage -center "$1" 2>/dev/null
  elif command -v notify-send >/dev/null 2>&1; then notify-send "Unreal Gold" "$1"
  fi
}

case "$(uname -m)" in
  x86_64|amd64)  cands=("System64:unreal-bin-amd64" "System:unreal-bin-x86") ;;
  aarch64|arm64) cands=("SystemARM64:unreal-bin-arm64") ;;
  i?86|x86)      cands=("System:unreal-bin-x86") ;;
  *)             cands=() ;;
esac
bindir=""; exe=""
for c in "${cands[@]}"; do
  if [[ -x "$root/${c%%:*}/${c#*:}" ]]; then bindir="${c%%:*}"; exe="${c#*:}"; break; fi
done
if [[ -z "$bindir" ]]; then
  say "This package has no engine for this computer ($(uname -m)).
The Linux zips are for x86-64 (linux-x64), ARM64 (linux-arm64) and 32-bit x86 (linux-x86): use the matching one."
  exit 1
fi
if [[ -z "$(find "$root/Maps" -maxdepth 1 -iname 'vortex2.unr' 2>/dev/null)" || -z "$(find "$root/Sounds" -maxdepth 1 -iname 'ambancient.uax' 2>/dev/null)" ]]; then
  say "Unreal Gold's game files were not found.

Copy the Maps, Music, Sounds and Textures folders from your Unreal Gold
(CD, GOG or Steam) into this folder, keeping the files this package already has
there (they are the 227 patch's newer ones):

$root

Then start the game again. README.txt has the details."
  exit 1
fi
need="2.35"; [[ "$bindir" == SystemARM64 ]] && need="2.34"           # what 227k's engine was built against
have="$(getconf GNU_LIBC_VERSION 2>/dev/null | awk '{print $2}')"
if [[ -n "$have" && "$(printf '%s\n%s\n' "$need" "$have" | sort -V | head -1)" != "$need" ]]; then
  say "This Linux is too old for OldUnreal's 227 engine: it needs glibc $need or newer, this system has $have
(Ubuntu 22.04, Debian 12, Fedora 36 or newer)."
  exit 1
fi

# OpenGLDrv is only in the ARM64 package (an older release's file may lie in the others' folder): there XOpenGLDrv takes its place
gl=XOpenGLDrv.XOpenGLRenderDevice; [[ "$bindir" == SystemARM64 && -f "$root/$bindir/OpenGLDrv.so" ]] && gl=OpenGLDrv.OpenGLRenderDevice
args=(); want=""
for a in "$@"; do
  case "$a" in
    --renderer=soft) want=SoftDrv.SoftwareRenderDevice ;;
    --renderer=gl) want=$gl ;;
    --renderer=xgl) want=XOpenGLDrv.XOpenGLRenderDevice ;;
    --renderer=xglex) want=XOpenGLDrvEX.XOpenGLRenderDevice ;;
    --renderer*) say "$a: --renderer=soft (software), gl, xgl or xglex (OpenGL, XOpenGL, XOpenGL with per-pixel lighting)."; exit 1 ;;
    *) args+=("$a") ;;
  esac
done
# 227 keeps its settings beside the engine when that folder is writable, else in ~/.Unreal/System. On the first start they are
# made here from the template (System64's names SDL2Drv, which only the switch would correct), then corrected like later ones.
if [[ -w "$root/$bindir" ]]; then ini="$root/$bindir/UnrealLinux.ini"; else ini="$HOME/.Unreal/System/UnrealLinux.ini"; fi
if [[ ! -f "$ini" ]]; then
  mkdir -p "$(dirname "$ini")" 2>/dev/null
  for t in "$root/$bindir/DefaultLinux.ini" "$root/System/DefaultLinux.ini"; do
    [[ -f "$t" ]] && { cp "$t" "$ini" 2>/dev/null; break; }
  done
fi
if [[ -f "$ini" ]]; then
  # The corrections 227's ForceSDLDrv would make, done once here so that -NoForceSDLDrv can keep the software renderer
  mods="$(cd "$root/$bindir" && ls -- *.so 2>/dev/null | sed 's/\.so$//' | tr '\n' ' ')"   # the devices this engine has
  tmp="$(mktemp)" || exit 1
  awk -v mods="$mods" -v want="$want" -v gl="$gl" '
    BEGIN { n = split(tolower(mods), m, " "); for (i = 1; i <= n; i++) have[m[i]] = 1 }
    function pkg(line,  v) { v = line; sub(/^[^=]*=/, "", v); sub(/\..*/, "", v); return tolower(v) }
    /^\[/ { s = tolower($0) }
    s ~ /^\[sdldrv\.sdlclient\]/ && /^UseJoystick=/ { next }       # the gamepad: 227 reads none without UseJoystick (after the header)
    s ~ /^\[sdldrv\.sdlclient\]/ && /^\[/ { print; print "UseJoystick=True"; sdl = 1; next }
    s ~ /^\[engine\.engine\]/ && /^ViewportManager=/ && $0 !~ /=SDLDrv\.SDLClient/ { print "ViewportManager=SDLDrv.SDLClient"; next }
    s ~ /^\[engine\.engine\]/ && /^AudioDevice=/ && !(pkg($0) in have) { print "AudioDevice=ALAudio.ALAudioSubsystem"; next }
    s ~ /^\[engine\.engine\]/ && /^(GameRenderDevice|WindowedRenderDevice)=/ {
      k = $0; sub(/=.*/, "", k)
      if (want != "") { print k "=" want; next }
      if (!(pkg($0) in have) || (pkg($0) == "opengldrv" && gl ~ /^X/)) { print k "=" gl; next } }
    { print }
    END { if (!sdl) { print ""; print "[SDLDrv.SDLClient]"; print "UseJoystick=True" } }' "$ini" > "$tmp" && ! cmp -s "$tmp" "$ini" && cat "$tmp" > "$ini"
  rm -f "$tmp"
  # the HD pack: ../HDTextures first in Paths (its packages replace the game's of the same name), last in LangPaths
  hd=0; compgen -G "$root/HDTextures/*.utx" >/dev/null && hd=1
  tmp="$(mktemp)" || exit 1
  awk -v on=$hd '
    { cr = ""; if (sub(/\r$/, "")) cr = "\r"; L[++n] = $0; C[n] = cr }
    END {
      for (i = 1; i <= n; i++) { t = L[i]; gsub(/\\/, "/", t); if (index(t, "../HDTextures/")) skip[i] = 1 }
      for (i = 1; i <= n; i++) if (!skip[i]) { lo = tolower(L[i]); if (!first && lo ~ /^paths=/) first = i; if (lo ~ /^langpaths=/) last = i }
      for (i = 1; i <= n; i++) {
        if (on && i == first) { print "Paths=../HDTextures/*.u" C[i]; print "Paths=../HDTextures/*.utx" C[i] }
        if (!skip[i]) print L[i] C[i]
        if (on && i == last) print "LangPaths=../HDTextures/*.<lang>" C[i]
      } }' "$ini" > "$tmp" && ! cmp -s "$tmp" "$ini" && cat "$tmp" > "$ini"
  rm -f "$tmp"
fi

[[ "${OU_SETTINGS_ONLY:-0}" == 1 ]] && exit 0      # (AppRun --prepare: the settings file is made, the game is not started)

cd "$root/$bindir" || exit 1
# The gamepad's D-pad and the restart from the game's menus: their libraries, when this engine has them, are preloaded into it (only
# into the engine). A restart ends the engine with exit code 85 (UGoldRestart) and the game is started again here: with the arguments the
# restart names, else with the options it had before, without the map.
pre=""
for m in UGoldRestart UGoldDpad; do [[ -f "$root/$bindir/$m.so" ]] && pre="${pre:+$pre:}$root/$bindir/$m.so"; done
restart="$(mktemp)" || exit 1; trap 'rm -f "$restart"' EXIT
while :; do
  : > "$restart"
  LD_PRELOAD="$pre${LD_PRELOAD:+${pre:+:}$LD_PRELOAD}" UGOLD_WINDOW_TITLE="Unreal Gold" UGOLD_RESTART_CODE=85 UGOLD_RESTART_ARGS="$restart" "./$exe" "${args[@]}" -NoForceSDLDrv
  code=$?
  [[ $code -eq 85 ]] || break
  opts=(); for a in "${args[@]}"; do [[ "$a" == -* ]] && opts+=("$a"); done
  read -r -a args <<< "$(tr '\n' ' ' < "$restart")"; args+=("${opts[@]}")
done
if [[ $code -ne 0 && $code -lt 128 ]]; then
  say "The game stopped with an error (exit code $code).
The log is $root/$bindir/$exe.log
If this computer has no suitable OpenGL (XOpenGL needs 3.3), start it with --renderer=soft (the software renderer)."
fi
exit $code
