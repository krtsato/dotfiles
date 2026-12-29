#!/bin/bash
# Prune regenerable caches that grow on this Mac and that nothing else cleans.
#
# usage: prune-dev-caches.sh [--apply] [--only <item>[,<item>...]]
#   items: uv, mise, npx, npm, xcode, devicesupport, goimports, runner, docker,
#          buildcache, chrome, misetar, xctest, appdelta, browsers, vscode,
#          updaters, brew, go   (default: all)
#   Without --apply it only lists what would go and how big it is.
#   go only warns: the Go build cache is measured, never removed.
#
# Everything removed here is downloaded or rebuilt again on next use; nothing
# here is user data. Each item checks its own "in use" condition and skips
# itself (exit status 1 at the end) instead of removing anything in doubt.
set -u

AGE_DAYS=30                       # age-based items: entries untouched this long
NIGHT_START=0130 NIGHT_END=0930   # nightly runner jobs; never touch runners then
DEV_ROOT=${DEV_ROOT:-$HOME/dev/me}
UV_CACHE=${UV_CACHE_DIR:-$HOME/.cache/uv}
NPX_DIR=${NPX_DIR:-$HOME/.npm/_npx}
DERIVED=${DERIVED:-$HOME/Library/Developer/Xcode/DerivedData}
DEVICE_SUPPORT=${DEVICE_SUPPORT:-$HOME/Library/Developer/Xcode/iOS DeviceSupport}
GOIMPORTS_CACHE=${GOIMPORTS_CACHE:-$HOME/Library/Caches/goimports}
CHROME_CACHE=${CHROME_CACHE:-$HOME/Library/Caches/Google/Chrome}
MISE_DATA=${MISE_DATA_DIR:-$HOME/.local/share/mise}
MISE_TARBALLS=$MISE_DATA/http-tarballs MISE_INSTALLS=$MISE_DATA/installs
XCTEST_DEVICES=${XCTEST_DEVICES:-$HOME/Library/Developer/XCTestDevices}
APP_DELTAS=${APP_DELTAS:-$HOME/Library/Containers/com.apple.CoreDevice.CoreDeviceService/Data/Library/Caches/AppInstallationBinaryDeltas}
CODE_ROOT=${CODE_ROOT:-$HOME/dev}         # searched for users of the test browsers
PUPPETEER_DIR=${PUPPETEER_CACHE_DIR:-$HOME/.cache/puppeteer}
PLAYWRIGHT_DIR=${PLAYWRIGHT_DIR:-$HOME/Library/Caches/ms-playwright}
APP_SUPPORT=${APP_SUPPORT:-$HOME/Library/Application Support}
USER_CACHES=${USER_CACHES:-$HOME/Library/Caches}
APPS_DIR=${APPS_DIR:-/Applications}
GO_CACHE_WARN_GB=${GO_CACHE_WARN_GB:-10}  # warn when the Go build cache passes this
FIND_UNUSED=$HOME/.claude/skills/upgrade-runtimes/scripts/find-unused-base-images.sh

apply=0
only=uv,mise,npx,npm,xcode,devicesupport,goimports,runner,docker,buildcache,chrome,misetar,xctest,appdelta,browsers,vscode,updaters,brew,go
while [ "$#" -gt 0 ]; do
  case $1 in
    --apply) apply=1 ;;
    --only) only=$2; shift ;;
    -h | --help) sed -n '2,13p' "$0"; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
  shift
done

skipped=0
want() { case ",$only," in *",$1,"*) return 0 ;; esac; return 1; }
# du with no operand measures the current directory, so an empty list is 0.
kb() { [ "$#" -gt 0 ] || { echo 0; return; }; du -sk "$@" 2>/dev/null | awk '{s += $1} END {print s + 0}'; }
human() { awk -v k="$1" 'BEGIN {printf (k >= 1048576 ? "%.1f GB" : "%.0f MB"), (k >= 1048576 ? k / 1048576 : k / 1024)}'; }
avail() { df -k / | awk 'NR == 2 {print $4}'; }
skip() { echo "  skip: $*"; skipped=1; }
section() { echo "=== $1"; }
# True when something under $1 changed within AGE_DAYS, or when that cannot be
# told (find failed): an unreadable entry is kept, never taken for old.
recent() {
  local out
  out=$(find "$1" -maxdepth "$2" -mtime -"$AGE_DAYS" -print -quit 2>/dev/null) || return 0
  [ -n "$out" ]
}
# Report freed space from df, which also counts clones and hard links correctly.
# pgrep exits 1 for "none found" and 2 or more when it could not look; only
# a clean "none found" counts as not running.
running() { local rc=0; pgrep "$@" >/dev/null 2>&1 || rc=$?; [ "$rc" -ne 1 ]; }
xcode_busy() { running -x Xcode || running -f xcodebuild; }
freed() { local k=$(($(avail) - $1)); [ "$k" -gt 0 ] || k=0; echo "  freed $(human "$k")"; }
remove() { local s; s=$(avail); rm -rf "$@" || skip "some of it could not be removed"; freed "$s"; }
# Docker frees space inside its VM, not on the host disk at once, so df would
# report 0. These read Docker's own usage of a type ("Images", "Build Cache")
# in KB, counting shared layers once, or -1 when docker gives no size.
docker_kb() {
  docker system df --format '{{.Type}}	{{.Size}}' 2>/dev/null | awk -F '\t' -v t="$1" '
    $1 == t { n = $2 + 0; u = $2; sub(/^[0-9.]+/, "", u)
              m = (u == "TB") ? 1e12 : (u == "GB") ? 1e9 : (u == "MB") ? 1e6 : (u == "kB" || u == "KB") ? 1e3 : 1
              printf "%d\n", n * m / 1024; found = 1 }
    END { if (!found) print -1 }'
}
docker_freed() {
  local after; after=$(docker_kb "$2")
  if [ "$1" -lt 0 ] || [ "$after" -lt 0 ]; then echo "  freed unknown (docker system df gave no size)"; return; fi
  local k=$(($1 - after)); [ "$k" -gt 0 ] || k=0; echo "  freed $(human "$k") (as Docker reports)"
}

# A process's Claude Code session, shown as its folder and terminal.
session_of() {
  local p=$1 n=0 c
  while [ "$n" -lt 8 ]; do
    n=$((n + 1))
    p=$(ps -o ppid= -p "$p" 2>/dev/null | tr -d ' ')
    [ -z "$p" ] || [ "$p" = 1 ] && break
    c=$(ps -o comm= -p "$p" 2>/dev/null)
    case $c in *claude*)
      echo "Claude Code in $(lsof -a -p "$p" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p') ($(ps -o tty= -p "$p" | tr -d ' '))"
      return ;;
    esac
  done
  ps -o command= -p "$1" 2>/dev/null | cut -c1-80 | grep . || echo "(exited since the check)"
}

if want uv; then
  section "uv cache ($UV_CACHE)"
  if [ ! -d "$UV_CACHE" ]; then
    echo "  nothing to prune"
  else
    # The lock comes first: it decides everything and takes a second, while
    # sizing a cache of a million small files takes far longer.
    holders=$(lsof -t "$UV_CACHE/.lock" 2>/dev/null | sort -u)
    if [ -n "$holders" ]; then
      skip "the cache is locked by:"
      for h in $holders; do echo "    pid $h: $(session_of "$h")"; done
      echo "    close those sessions (an MCP server started with uvx holds the lock for the whole session), then rerun"
    elif [ "$apply" = 1 ]; then
      # freed() reads df, so the size is not needed here.
      s=$(avail); uv cache clean >/dev/null 2>&1 || skip "uv cache clean failed"; freed "$s"
    else
      echo "  measuring size..."
      # uv cache size reads uv's own index (8 s for 1.3 million files against
      # 37 s for du); fall back to du on a uv without that subcommand.
      if bytes=$(uv cache size 2>/dev/null) && [ -n "$bytes" ]; then
        echo "  size $(human $((bytes / 1024)))"
      else
        echo "  size $(human "$(kb "$UV_CACHE")")"
      fi
    fi
  fi
fi

if want mise; then
  section "mise versions no config asks for"
  list=$(mise ls --prunable 2>/dev/null)
  if [ -z "$list" ]; then
    echo "  nothing to prune"
  else
    printf '%s\n' "$list" | sed 's/^/  /'
    if [ "$apply" = 1 ]; then s=$(avail); mise prune -y >/dev/null 2>&1 || skip "mise prune failed"; freed "$s"; fi
  fi
fi

if want npx; then
  section "npx packages untouched for $AGE_DAYS days ($NPX_DIR)"
  # In use = named in a process's arguments, or open / the working directory
  # of any process (a server started as "node server.js" inside the package).
  # shellcheck disable=SC2009  # the package path is in the arguments, which pgrep cannot print
  args=$(ps -axo command= | grep -oE "$NPX_DIR/[^/[:space:]]+")
  open_files=$(lsof -Fn 2>/dev/null | sed -n 's/^n//p')
  if [ -z "$open_files" ]; then
    skip "lsof listed no open files, so packages in use cannot be told apart"
    want_npx=0
  else
    want_npx=1
  fi
  inuse=" $(printf '%s\n%s\n' "$args" "$open_files" | grep -oE "$NPX_DIR/[^/[:space:]]+" \
    | sort -u | xargs -n1 basename 2>/dev/null | grep -v '^\[' | tr '\n' ' ') "  # drop this grep's own pattern
  old=()
  for d in "$NPX_DIR"/*/; do
    [ "$want_npx" = 1 ] || break
    [ -d "$d" ] || continue
    d=${d%/}
    recent "$d" 2 && continue
    case $inuse in *" ${d##*/} "*) continue ;; esac
    old+=("$d")
  done
  echo "  ${#old[@]} of $(find "$NPX_DIR" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l | tr -d ' '), $(human "$(kb ${old[@]+"${old[@]}"})") (in use, kept:${inuse% })"
  if [ "$apply" = 1 ] && [ "${#old[@]}" -gt 0 ]; then s=$(avail); rm -rf "${old[@]}"; freed "$s"; fi
fi

if want npm; then
  # npm keeps its downloads in <cache>/_cacache; --cache names the parent, so
  # the folder measured and the folder cleaned are the same one.
  NPM_CACHE=${NPM_CACHE:-$(npm config get cache 2>/dev/null)/_cacache}
  NPM_CACHE=${NPM_CACHE%/}
  section "npm download cache ($NPM_CACHE)"
  # Any npm process may be reading or writing the cache, so every one blocks,
  # with one exception: npx servers run as "npm exec ..." (or "npm x") for a
  # whole session but read the cache only until the package starts, which npm
  # runs as a child from <npx dir>/<hash>/node_modules/.bin. Any other child
  # (git during a fetch) proves nothing, however long it has run.
  # A failed ps is not "nothing running": the list is read first, then parsed.
  procs=$(ps -axo pid=,ppid=,command= 2>/dev/null) || procs=
  fetching=$(printf '%s\n' "$procs" | awk '
    $0 ~ /\/_npx\/[^\/]+\/node_modules\/\.bin\// { started[$2] = 1 }
    $3 == "npm" { npm[$1] = $0; ex[$1] = ($4 == "exec" || $4 == "x") }
    END { for (p in npm) if (!(ex[p] && (p in started))) print npm[p] }')
  if [ "${NPM_CACHE##*/}" != _cacache ]; then
    skip "NPM_CACHE must end in /_cacache, the folder npm cleans"
  elif [ ! -d "$NPM_CACHE" ]; then
    echo "  nothing to prune"
  elif [ -z "$procs" ]; then
    skip "ps listed no processes, so a running download cannot be ruled out"
  elif [ -n "$fetching" ]; then
    skip "npm may be using the cache:"
    printf '%s\n' "$fetching" | cut -c1-100 | sed 's/^/    /'
  else
    echo "  size $(human "$(kb "$NPM_CACHE")")"
    if [ "$apply" = 1 ]; then
      s=$(avail)
      npm cache clean --force --cache "${NPM_CACHE%/_cacache}" >/dev/null 2>&1 || skip "npm cache clean failed"
      freed "$s"
    fi
  fi
fi

if want xcode; then
  section "Xcode DerivedData untouched for $AGE_DAYS days"
  if xcode_busy; then
    skip "Xcode or xcodebuild is running (or pgrep could not tell)"
  else
    old=()
    for d in "$DERIVED"/*/; do
      [ -d "$d" ] || continue
      recent "$d" 3 || old+=("${d%/}")
    done
    echo "  ${#old[@]} of $(find "$DERIVED" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l | tr -d ' '), $(human "$(kb ${old[@]+"${old[@]}"})")"
    if [ "$apply" = 1 ] && [ "${#old[@]}" -gt 0 ]; then s=$(avail); rm -rf "${old[@]}"; freed "$s"; fi
  fi
fi

if want devicesupport; then
  section "iOS DeviceSupport older than the newest per device model"
  # Folders are "<model> <iOS version> (<build>)" and hold that iOS's symbols.
  # Only the newest per model is kept: a device once updated never gives an
  # older version back, so an old folder is needed only to read crash reports
  # from that older iOS. The dry run lists them for a person to approve.
  if xcode_busy; then
    skip "Xcode or xcodebuild is running (or pgrep could not tell)"
  elif [ ! -d "$DEVICE_SUPPORT" ]; then
    echo "  nothing to prune"
  else
    # Only names of the exact form "<model> <x.y[.z]> (<build>)" take part; any
    # other folder is kept, and so is every folder of a model whose newest
    # version cannot be told.
    names=$(find "$DEVICE_SUPPORT" -mindepth 1 -maxdepth 1 -type d -exec basename {} \; \
      | grep -E '^[^ ]+ [0-9]+(\.[0-9]+)+ \(.+\)$')
    old=()
    for m in $(printf '%s\n' "$names" | cut -d' ' -f1 | sort -u); do
      of_model=$(printf '%s\n' "$names" | awk -v m="$m" '$1 == m')
      # Compare the iOS version only: every build of the newest version stays.
      newest=$(printf '%s\n' "$of_model" | cut -d' ' -f2 | sort -V | tail -n 1)
      printf '%s\n' "$newest" | grep -qE '^[0-9]+(\.[0-9]+)+$' || { skip "DeviceSupport $m: newest version unclear; kept"; continue; }
      while IFS= read -r n; do
        [ "$(printf '%s\n' "$n" | cut -d' ' -f2)" != "$newest" ] && old+=("$DEVICE_SUPPORT/$n")
      done <<EOF
$of_model
EOF
    done
    echo "  ${#old[@]} of $(find "$DEVICE_SUPPORT" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' '), $(human "$(kb ${old[@]+"${old[@]}"})")"
    for o in ${old[@]+"${old[@]}"}; do echo "    ${o##*/}"; done
    if [ "$apply" = 1 ] && [ "${#old[@]}" -gt 0 ]; then s=$(avail); rm -rf "${old[@]}"; freed "$s"; fi
  fi
fi

if want goimports; then
  section "goimports index ($GOIMPORTS_CACHE)"
  # Rebuilt by the editor on demand; a running gopls may be writing it.
  if [ ! -d "$GOIMPORTS_CACHE" ]; then
    echo "  nothing to prune"
  elif running -x gopls || running -x goimports; then
    skip "gopls or goimports is running (or pgrep could not tell)"
  else
    echo "  size $(human "$(kb "$GOIMPORTS_CACHE")")"
    if [ "$apply" = 1 ]; then s=$(avail); rm -rf "$GOIMPORTS_CACHE"; freed "$s"; fi
  fi
fi

if want runner; then
  section "self-hosted runner leftovers (old runner versions, _update, unused Go)"
  now=$(date +%H%M)
  if [ "$now" -ge "$NIGHT_START" ] && [ "$now" -lt "$NIGHT_END" ]; then
    skip "nightly jobs run between $NIGHT_START and $NIGHT_END"
  else
    for meta in "$DEV_ROOT"/*/actions-runners/.runner "$DEV_ROOT"/*/actions-runners/*/.runner; do
      [ -f "$meta" ] || continue
      d=${meta%/.runner}
      name=$(jq -r .agentName "$meta"); slug=$(jq -r .gitHubUrl "$meta" | sed -E 's#^https://github.com/##; s#/$##')
      repo=$DEV_ROOT/${slug#*/}
      busy=$(gh api "repos/$slug/actions/runners" --jq ".runners[] | select(.name == \"$name\") | .busy" 2>/dev/null)
      if [ "$busy" != false ] || running -f "$d/bin[^ ]*/Runner.Worker"; then
        skip "$name: busy or unknown (gh said '${busy:-nothing}')"; continue
      fi
      targets=()
      newest() { printf '%s\n' "$d"/"$1".* | sed 's#.*/##' | sort -V | tail -n 1; }
      # layout prints "linked <bin> <externals>" when bin/externals link to the
      # newest unpacked versions, "fresh" when the runner never self-updated
      # (bin/externals are the unpacked originals and no bin.*/externals.* exist,
      # so no old version exists), and "unknown" otherwise. Called before and
      # after stopping the service so both checks use the same rules.
      # A link counts only when it points straight at "$d/<kind>.<digits and dots>"
      # (absolute, as the runner writes it, or relative); anything else, such as
      # a nested path or a name with spaces, is unknown.
      vername() {
        local t n; t=$(readlink "$d/$1"); n=${t##*/}
        case ${n#"$1".} in '' | *[!0-9.]*) return ;; esac
        [ "$n" != "${n#"$1".}" ] && { [ "$t" = "$d/$n" ] || [ "$t" = "$n" ]; } && echo "$n"
      }
      layout() {
        local lb le x
        lb=$(vername bin); le=$(vername externals)
        if [ -n "$lb" ] && [ -n "$le" ] && [ -d "$d/$lb" ] && [ -d "$d/$le" ] \
           && [ ! -L "$d/$lb" ] && [ ! -L "$d/$le" ] \
           && [ "$(newest bin)" = "$lb" ] && [ "$(newest externals)" = "$le" ]; then
          echo "linked $lb $le"; return
        fi
        if [ -L "$d/bin" ] || [ -L "$d/externals" ]; then echo unknown; return; fi
        # _work/_update means a first self-update has begun; not fresh any more.
        if [ -d "$d/bin" ] && [ -d "$d/externals" ] && [ ! -e "$d/_work/_update" ]; then
          for x in "$d"/bin.* "$d"/externals.*; do [ -e "$x" ] && { echo unknown; return; }; done
          echo fresh; return
        fi
        echo unknown
      }
      # Read the layout once; the kept names and the post-stop comparison both
      # come from this single reading, so a link switch in between is caught.
      lay=$(layout)
      case $lay in
        linked*)
          # Split without a here-string: bash 3.2 backs <<< with a temp file, and a
          # failed read would leave the previous runner's names in b and e.
          r=${lay#linked }; b=${r%% *}; e=${r#* }
          for o in "$d"/bin.* "$d"/externals.*; do
            n=${o##*/}; v=${n#*.}
            # Only real version directories are removed; anything else is kept.
            case $v in '' | *[!0-9.]*) continue ;; esac
            [ -d "$o" ] && [ ! -L "$o" ] || continue
            case $n in "$b" | "$e") ;; *) targets+=("$o") ;; esac
          done
          [ -d "$d/_work/_update" ] && targets+=("$d/_work/_update") ;;
        # _work/_update is left alone for a fresh runner: in that layout it can
        # only mean a first self-update is in progress.
        fresh) ;;
        *) skip "$name: bin/externals links are unreadable or a newer version is unpacked"; continue ;;
      esac
      # Go versions: keep exactly what the workflows pin; any range, matrix or
      # go-version-file makes the needed set unknown, so keep everything.
      specs=$(grep -rhE '^[[:space:]]*go-version(-file)?:' "$repo/.github/workflows" 2>/dev/null \
        | sed -E "s/^[^:]*:[[:space:]]*//; s/[\"' ]//g")
      if [ -d "$d/_work/_tool/go" ]; then
        if [ -z "$specs" ] || grep -rqE '^[[:space:]]*go-version-file:' "$repo/.github/workflows" \
           || printf '%s\n' "$specs" | grep -qvxE '[0-9]+\.[0-9]+\.[0-9]+'; then
          skip "$name: go-version is not a full x.y.z everywhere; Go versions kept"
        else
          for vd in "$d/_work/_tool/go"/*/; do
            # An empty dir leaves the glob unexpanded; that is not a version.
            [ -d "$vd" ] || continue
            v=$(basename "$vd")
            printf '%s\n' "$specs" | grep -qxF "$v" || targets+=("${vd%/}")
          done
        fi
      fi
      echo "  $name: ${#targets[@]} item(s), $(human "$(kb ${targets[@]+"${targets[@]}"})")"
      for t in ${targets[@]+"${targets[@]}"}; do echo "    ${t#"$d"/}"; done
      if [ "$apply" = 1 ] && [ "${#targets[@]}" -gt 0 ]; then
        (cd "$d" && ./svc.sh stop >/dev/null) || { skip "$name: svc.sh stop failed"; continue; }
        # Re-check once stopped: a job or a self-update may have begun after the
        # checks above. Anything different means the list is stale; remove nothing.
        if running -f "$d/bin[^ ]*/Runner.Worker" \
           || [ "$(layout)" != "$lay" ]; then
          skip "$name: changed while stopping; nothing removed"
          (cd "$d" && ./svc.sh start >/dev/null) || skip "$name: svc.sh start failed; start it by hand"
          continue
        fi
        s=$(avail); rm -rf "${targets[@]}"; freed "$s"
        (cd "$d" && ./svc.sh start >/dev/null) || skip "$name: svc.sh start failed; start it by hand"
      fi
    done
  fi
fi

if want docker; then
  section "Docker base images written nowhere"
  if ! docker info >/dev/null 2>&1; then
    skip "Docker is not running"
  elif [ ! -x "$FIND_UNUSED" ]; then
    skip "$FIND_UNUSED is missing"
  else
    rc=0; out=$("$FIND_UNUSED") || rc=$?
    printf '%s\n' "$out" | sed 's/^/  /'
    unused=$(printf '%s\n' "$out" | sed -n 's/^unused //p')
    if [ "$rc" -ne 0 ]; then
      skip "the search failed; nothing removed"
    elif printf '%s\n' "$out" | grep -q '^check-by-eye '; then
      skip "a FROM builds its base from a variable; read it, then remove by hand"
    elif [ "$apply" = 1 ] && [ -n "$unused" ]; then
      s=$(docker_kb Images)
      for img in $unused; do
        if [ -n "$(docker ps -aq --filter "ancestor=$img")" ]; then skip "$img: a container uses it"; continue; fi
        docker image rm "$img" >/dev/null || skip "$img: docker image rm refused"
      done
      docker_freed "$s" Images
    fi
  fi
fi

if want buildcache; then
  section "Docker build cache no image layer holds"
  # Without --all, builder prune removes cache that no image's own layers hold.
  # That includes intermediate stages of multi-stage builds and RUN --mount
  # caches, so the next build of such an image is slower once; all of it is
  # rebuilt from the Dockerfile, so nothing is lost.
  if ! docker info >/dev/null 2>&1; then
    skip "Docker is not running"
  elif running -f 'docker(-buildx)? (buildx |compose )?build( |$)'; then
    skip "a docker build is running (or pgrep could not tell)"
  else
    docker system df 2>/dev/null | awk '$1 == "Build" {print "  total " $5 ", reclaimable " $6}'
    if [ "$apply" = 1 ]; then s=$(docker_kb "Build Cache"); docker builder prune -f >/dev/null 2>&1 || skip "docker builder prune failed"; docker_freed "$s" "Build Cache"; fi
  fi
fi

if want chrome; then
  section "Chrome cache ($CHROME_CACHE)"
  # Cache only: history, cookies and sign-ins live under Application Support.
  # Chrome writes here while it runs, so it is never quit from this script.
  if [ ! -d "$CHROME_CACHE" ]; then
    echo "  nothing to prune"
  elif running -x 'Google Chrome'; then
    skip "Chrome is running (or pgrep could not tell); quit it (osascript -e 'tell application \"Google Chrome\" to quit'), then rerun"
  else
    echo "  size $(human "$(kb "$CHROME_CACHE")")"
    if [ "$apply" = 1 ]; then s=$(avail); find "$CHROME_CACHE" -mindepth 1 -maxdepth 1 -exec rm -rf {} +; freed "$s"; fi
  fi
fi

if want misetar; then
  section "mise unpacked archives no install links to ($MISE_TARBALLS)"
  # The http backend unpacks here and links installs/<tool>/<version> to it.
  # mise prune looks only at installs/, so an archive outlives its version.
  if [ ! -d "$MISE_TARBALLS" ]; then
    echo "  nothing to prune"
  elif running -f '(^|/)mise (.* )?(install|i|use|u|upgrade|up|x|exec|run|r)( |$)'; then
    skip "mise may be installing (or pgrep could not tell)"
  elif ! links=$(find "$MISE_INSTALLS/" -maxdepth 4 -type l -exec stat -f %Y {} + 2>/dev/null); then
    skip "the links under $MISE_INSTALLS could not be read"
  else
    old=()
    for d in "$MISE_TARBALLS"/*/; do
      [ -d "$d" ] || continue
      d=${d%/}
      recent "$d" 0 && continue
      printf '%s\n' "$links" | grep -qF "${d##*/}" || old+=("$d")
    done
    echo "  ${#old[@]} of $(find "$MISE_TARBALLS" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' '), $(human "$(kb ${old[@]+"${old[@]}"})")"
    if [ "$apply" = 1 ] && [ "${#old[@]}" -gt 0 ]; then remove "${old[@]}"; fi
  fi
fi

if want xctest; then
  section "Simulator clones left by parallel tests ($XCTEST_DEVICES)"
  # xcodebuild clones a simulator per test worker into its own "testing" set
  # and clones again when it needs one; the ordinary simulators are not here.
  if xcode_busy; then
    skip "Xcode or xcodebuild is running (or pgrep could not tell)"
  else
    # Counted from simctl, not from folders: empty husks of deleted clones stay.
    if [ -z "$(find "$XCTEST_DEVICES" -mindepth 1 -maxdepth 1 -type d 2>/dev/null)" ]; then
      echo "  nothing to prune"
    elif ! list=$(xcrun simctl --set testing list devices 2>/dev/null); then
      skip "simctl could not list the testing set"
    elif printf '%s\n' "$list" | grep -qE '\((Booted|Booting|Creating|Shutting Down)\)'; then
      skip "a test simulator is running"
    else
      # Only xcodebuild's own "Clone <n> of <device>"; a device someone made in
      # this set by hand has another name and stays.
      ids=$(printf '%s\n' "$list" | sed -nE 's/^ *Clone [0-9]+ of .* \(([0-9A-F-]{36})\) \(Shutdown\).*/\1/p')
      old=(); for u in $ids; do old+=("$XCTEST_DEVICES/$u"); done
      echo "  ${#old[@]} item(s), $(human "$(kb ${old[@]+"${old[@]}"})")"
      if [ "$apply" = 1 ] && [ "${#old[@]}" -gt 0 ]; then
        s=$(avail)
        # shellcheck disable=SC2086  # one UDID per word
        xcrun simctl --set testing delete $ids >/dev/null 2>&1 || skip "simctl delete failed"
        freed "$s"
      fi
    fi
  fi
fi

if want appdelta; then
  section "Device install deltas untouched for $AGE_DAYS days (AppInstallationBinaryDeltas)"
  # <bundle id>/<hash>/: an earlier build kept so that the next install on a
  # device sends only the difference. Without it the whole app is sent once.
  if xcode_busy || running -x devicectl; then
    skip "Xcode, xcodebuild or devicectl is running (or pgrep could not tell)"
  elif [ ! -d "$APP_DELTAS" ]; then
    echo "  nothing to prune"
  else
    old=(); total=0
    for d in "$APP_DELTAS"/*/*/; do
      [ -d "$d" ] || continue
      total=$((total + 1))
      recent "$d" 2 || old+=("${d%/}")
    done
    echo "  ${#old[@]} of $total, $(human "$(kb ${old[@]+"${old[@]}"})")"
    if [ "$apply" = 1 ] && [ "${#old[@]}" -gt 0 ]; then remove "${old[@]}"; fi
  fi
fi

if want browsers; then
  section "Test browsers no installed tool asks for (Puppeteer, Playwright)"
  # Puppeteer: every puppeteer-core names the exact builds it runs in
  # revisions.js, so a build named by none of them has no user left.
  if [ ! -d "$PUPPETEER_DIR" ]; then
    echo "  puppeteer: nothing to prune"
  elif running -f "$PUPPETEER_DIR/"; then
    skip "a Puppeteer browser is running (or pgrep could not tell)"
  else
    roots=()
    for r in "$NPX_DIR" "$CODE_ROOT" "$HOME/go/src" "$HOME/.local/share" /opt/homebrew/lib/node_modules; do
      [ -d "$r" ] && roots+=("$r")
    done
    if [ "${#roots[@]}" -eq 0 ] || ! revs=$(find "${roots[@]}" -path '*puppeteer-core*' -name revisions.js 2>/dev/null); then
      skip "the search for puppeteer-core failed; its browsers are kept"
    else
      # A revisions.js that names no build means the format changed; keep all.
      # Piped, not a here-document: bash 3.2 backs those with a temp file, and
      # a full disk would then read as "nothing is asked for".
      asked=$(printf '%s\n' "$revs" | while IFS= read -r f; do
        [ -n "$f" ] || continue
        grep -oE "['\"][^'\"]*[0-9]+\.[0-9]+[^'\"]*['\"]" "$f" 2>/dev/null | tr -d "'\"" | grep . || echo "unread $f"
      done; echo "end-of-list")
      unread=$(printf '%s\n' "$asked" | sed -n 's/^unread //p')
      [ "${asked##*end-of-list}" = "" ] && [ -n "$asked" ] || unread="the search result"
      if [ -n "$unread" ]; then
        skip "no browser version readable in $unread; Puppeteer browsers kept"
      else
        old=()
        for d in "$PUPPETEER_DIR"/*/*; do
          [ -e "$d" ] || continue
          recent "$d" 0 && continue
          n=${d##*/}
          case $n in
            *.zip) old+=("$d") ;;  # a download whose unpacking never finished
            *-*) printf '%s\n' "$asked" | grep -qxF "${n#*-}" || old+=("$d") ;;
          esac
        done
        echo "  puppeteer: ${#old[@]} item(s), $(human "$(kb ${old[@]+"${old[@]}"})")"
        for o in ${old[@]+"${old[@]}"}; do echo "    ${o#"$PUPPETEER_DIR"/}"; done
        if [ "$apply" = 1 ] && [ "${#old[@]}" -gt 0 ]; then remove "${old[@]}"; fi
      fi
    fi
  fi
  # Playwright: .links/<hash> holds the path of each playwright-core that uses
  # this folder. Playwright itself cleans up while one of them still exists.
  if [ ! -d "$PLAYWRIGHT_DIR" ]; then
    echo "  playwright: nothing to prune"
  elif running -f "$PLAYWRIGHT_DIR/"; then
    skip "a Playwright browser is running (or pgrep could not tell)"
  else
    seen=0; alive=
    for f in "$PLAYWRIGHT_DIR"/.links/*; do
      [ -f "$f" ] || continue
      seen=1; t=$(cat "$f" 2>/dev/null)
      # A path on a detached volume is not proof that its user is gone.
      case $t in '' | /Volumes/*) alive=${t:-$f} ;; *) [ -e "$t" ] && alive=$t ;; esac
    done
    if [ "$seen" = 0 ]; then
      echo "  playwright: kept (no .links, so its users cannot be told)"
    elif [ -n "$alive" ]; then
      echo "  playwright: kept (used by $alive)"
    else
      echo "  playwright: all, $(human "$(kb "$PLAYWRIGHT_DIR")")"
      if [ "$apply" = 1 ]; then remove "$PLAYWRIGHT_DIR"; fi
    fi
  fi
fi

if want vscode; then
  section "VS Code webview cache (WebStorage/*/CacheStorage)"
  # Copies of the local files and images that panels showed. Settings, history
  # and extension data live in other folders, including WebStorage's own rest.
  old=()
  for d in "$APP_SUPPORT/Code/WebStorage"/*/CacheStorage "$APP_SUPPORT/Code - Insiders/WebStorage"/*/CacheStorage; do
    [ -d "$d" ] && old+=("$d")
  done
  if [ "${#old[@]}" -eq 0 ]; then
    echo "  nothing to prune"
  elif running -f '/Visual Studio Code( - Insiders)?\.app/Contents/MacOS/'; then
    skip "VS Code is running (or pgrep could not tell); quit it, then rerun"
  else
    echo "  size $(human "$(kb "${old[@]}")")"
    if [ "$apply" = 1 ]; then remove "${old[@]}"; fi
  fi
fi

if want updaters; then
  section "App updates already installed (*-updater, *.ShipIt)"
  # A download may still be waiting to be installed, so its version is read
  # from the app inside it and compared with the app in /Applications.
  plist_value() { plutil -extract "$2" raw -o - "$1" 2>/dev/null; }
  # judge <what to remove> <Info.plist of the downloaded app> <its app name>
  judge() {
    local installed="$APPS_DIR/$3" want_v have_v id
    # The build number follows, as two builds can share one display version.
    want_v=$(plist_value "$2" CFBundleShortVersionString)-$(plist_value "$2" CFBundleVersion)
    have_v=$(plist_value "$installed/Contents/Info.plist" CFBundleShortVersionString)-$(plist_value "$installed/Contents/Info.plist" CFBundleVersion)
    id=$(plist_value "$2" CFBundleIdentifier)
    if [ -z "$id" ] || [ -z "${want_v%%-*}" ] || [ -z "${want_v##*-}" ] \
       || [ -z "${have_v%%-*}" ] || [ -z "${have_v##*-}" ] \
       || [ "$id" != "$(plist_value "$installed/Contents/Info.plist" CFBundleIdentifier)" ]; then
      echo "    kept: ${1##*/} (cannot be matched to an app in $APPS_DIR)"
    elif [ "$(printf '%s\n%s\n' "$want_v" "$have_v" | sort -V | tail -n 1)" != "$have_v" ]; then
      echo "    kept: ${3%.app} $want_v is waiting to be installed (now $have_v)"
    elif running -f "$installed/Contents/MacOS/"; then
      skip "${3%.app} is running (or pgrep could not tell); quit it, then rerun"
    else
      old+=("$1"); echo "    ${3%.app} $want_v (now $have_v)"
    fi
  }
  old=()
  if ! tmp=$(mktemp -d); then
    skip "mktemp failed"
  else
    for d in "$USER_CACHES"/*-updater "$APP_SUPPORT/Caches"/*-updater; do
      [ -d "$d/pending" ] || continue
      zips=$(find "$d/pending" -maxdepth 1 -name '*.zip' 2>/dev/null)
      # None, or more than one: which app this is cannot be told.
      [ "$(printf '%s\n' "$zips" | grep -c .)" = 1 ] || { echo "    kept: ${d##*/} (not exactly one download)"; continue; }
      inner=$(unzip -Z1 "$zips" 2>/dev/null | grep -E '^[^/]+\.app/Contents/Info\.plist$')
      if [ -z "$inner" ] || ! unzip -p "$zips" "$inner" >"$tmp/Info.plist" 2>/dev/null; then
        echo "    kept: ${d##*/} (no readable app inside)"; continue
      fi
      judge "$d" "$tmp/Info.plist" "${inner%%/*}"
    done
    for a in "$USER_CACHES"/*.ShipIt/update.*/*.app; do
      [ -d "$a" ] || continue
      judge "${a%/*}" "$a/Contents/Info.plist" "${a##*/}"
    done
    rm -rf "$tmp"
    echo "  ${#old[@]} item(s), $(human "$(kb ${old[@]+"${old[@]}"})")"
    if [ "$apply" = 1 ] && [ "${#old[@]}" -gt 0 ]; then remove "${old[@]}"; fi
  fi
fi

if want brew; then
  section "Homebrew old versions and downloads (brew cleanup --prune=all)"
  # --prune=all also drops downloads of what is installed now (the plain
  # command keeps 120 days of them); a reinstall downloads them again.
  if ! command -v brew >/dev/null; then
    echo "  nothing to prune (no brew)"
  # brew runs as bash (brew.sh: update, auto-update) and then as ruby (brew.rb).
  elif running -f '(bin/ruby|bash) .*/Library/Homebrew/brew\.(rb|sh)'; then
    skip "brew is running (or pgrep could not tell)"
  # cleanup also runs autoremove by default, which uninstalls formulae no
  # other formula depends on; that is removing software, not a cache.
  elif ! plan=$(HOMEBREW_NO_AUTOREMOVE=1 brew cleanup --prune=all -n 2>/dev/null); then
    skip "brew cleanup -n failed; nothing removed"
  else
    # An old version a running program still has open is kept: its kegs are
    # listed by the dry run, and any open file under one stops the whole item.
    cellar=$(brew --cellar)
    kegs=$(printf '%s\n' "$plan" | awk -v c="$cellar/" 'index($0, "Would remove: " c) == 1 {print $3}')
    # A failed lsof may have listed only part of what is open, so it stops too.
    lsof_ok=1; listing=$(lsof -Fn 2>/dev/null) || lsof_ok=0
    open_files=$(printf '%s\n' "$listing" | sed -n 's/^n//p')
    # lsof sees only this user's processes, so a Homebrew program run by
    # another user (sudo brew services) makes old versions unprovable too.
    # The program itself (comm) is matched, not its arguments: root runs
    # "login ... /opt/homebrew/bin/zsh" for every terminal.
    ps_ok=1; users=$(ps -axo user=,comm= 2>/dev/null) || ps_ok=0
    others=$(printf '%s\n' "$users" | awk -v me="$(id -un)" -v pre="$(brew --prefix)/" '$1 != me && index($2, pre) == 1 {print $1}' | sort -u | tr '\n' ' ')
    held=
    if [ -n "$kegs" ] && { [ "$lsof_ok" = 0 ] || [ -z "$open_files" ]; }; then
      held=" (lsof failed or listed nothing, so none can be ruled out)"
    elif [ -n "$kegs" ] && [ "$ps_ok" = 0 ]; then
      held=" (ps failed, so programs of other users cannot be ruled out)"
    elif [ -n "$kegs" ] && [ -n "$others" ]; then
      held=" (Homebrew programs run as ${others% }, which lsof cannot see)"
    else
      for k in $kegs; do
        # The keg itself (a working directory) or anything under it.
        printf '%s\n' "$open_files" | awk -v k="$k" '$0 == k || index($0, k "/") == 1 {f = 1} END {exit !f}' \
          && held="$held ${k#"$cellar"/}"
      done
    fi
    echo "  $(printf '%s\n' "$plan" | grep -c '^Would remove:') item(s), $(printf '%s\n' "$plan" | sed -n 's/.*would free approximately //p' | sed 's/ of disk space.//' | grep . || echo '0 MB')"
    for k in $kegs; do echo "    old version ${k#"$cellar"/}"; done
    if [ -n "$held" ]; then
      skip "an old version is still open:$held; quit what uses it, then rerun"
    elif [ "$apply" = 1 ]; then
      s=$(avail); HOMEBREW_NO_AUTOREMOVE=1 brew cleanup --prune=all >/dev/null 2>&1 || skip "brew cleanup failed"; freed "$s"
    fi
  fi
fi

if want go; then
  section "Go build cache (warning only; never removed here)"
  # go clean -cache under a running build breaks that build, and Go trims only
  # entries unused for 5 days, so a cache in daily use keeps growing (31 GB on
  # 2026-11-14). Say so and leave the choice of when to a person.
  gocache=${GOCACHE:-$(cd "$DEV_ROOT" 2>/dev/null && mise x -- go env GOCACHE 2>/dev/null)}
  [ -n "$gocache" ] || gocache=$HOME/Library/Caches/go-build
  if [ ! -d "$gocache" ]; then
    echo "  nothing to measure ($gocache)"
  else
    warn_gb=$GO_CACHE_WARN_GB
    case $warn_gb in
      # Whole GB, at most 6 digits, so the KB product below cannot overflow.
      '' | *[!0-9]* | ???????*) skip "GO_CACHE_WARN_GB='$warn_gb' is not whole GB (up to 6 digits); using 10"; warn_gb=10 ;;
      *) warn_gb=$((10#$warn_gb)) ;;  # 08 is decimal here, not a bad octal
    esac
    k=$(kb "$gocache")
    echo "  size $(human "$k") ($gocache)"
    if [ "$k" -ge $((warn_gb * 1048576)) ]; then
      echo "  warn: over $warn_gb GB. With no go build/test running and every runner idle, run:"
      # Name the measured cache, so the command clears the one warned about.
      printf '    (cd %q && GOCACHE=%q mise x -- go clean -cache)\n' "$DEV_ROOT" "$gocache"
      echo "    the next build of each repo is slower once; nothing else is lost"
    fi
  fi
fi

[ "$apply" = 1 ] || echo "(dry run: nothing removed; rerun with --apply)"
exit "$skipped"
