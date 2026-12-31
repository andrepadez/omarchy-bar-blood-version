#!/usr/bin/env bash
# Reads the newest release from Blood's public Atom feed and prints six lines:
#   tag, release page URL, updated timestamp, "1" if the tag changed since the
#   last run (0 on the very first run, so installing never notifies), previous tag,
#   and the locally installed Blood version (empty if it cannot be read).
# Everything read from the feed is validated before it is printed.
set -u

# The installed version, so the widget can tell when it is behind. The shell's
# PATH does not include ~/.blood/bin, so look there when `blood` is not found.
# Prints nothing when Blood is not installed or does not answer within 5 seconds.
read_local_version() {
  local blood_bin first
  blood_bin="${BLOOD_BIN:-$(command -v blood 2>/dev/null || true)}"
  [ -x "$blood_bin" ] || blood_bin="$HOME/.blood/bin/blood"
  [ -x "$blood_bin" ] || return 0
  first=$(timeout 5 "$blood_bin" version 2>/dev/null | head -n1)
  if [[ "$first" =~ ^blood[[:space:]]+([A-Za-z0-9._+-]{1,40})([[:space:]]|$) ]]; then
    printf '%s' "${BASH_REMATCH[1]}"
  fi
}

# `--local` prints only the installed version, with no network or state: the
# widget uses it to notice an update finishing without asking GitHub again.
if [ "${1:-}" = "--local" ]; then
  read_local_version
  printf '\n'
  exit 0
fi

FEED="https://github.com/anomalyco/blood/releases.atom"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy"
STATE="$STATE_DIR/blood-release.last"

# The feed carries every release's full notes; the newest entry comes first, so
# the first 400 KB is plenty. Output is capped by head, not trusted to be small.
xml=$(curl -fsS -m 20 --max-filesize 5000000 -A "omarchy-blood-release" "$FEED" 2>/dev/null | head -c 400000)
[ -n "$xml" ] || exit 1

entry=$(printf '%s' "$xml" | awk '/<entry>/{f=1} f{print} /<\/entry>/{if (f) exit}' | head -c 20000)
tag=$(printf '%s' "$entry" | grep -o -m1 '<title>[^<]*</title>' | head -n1 | sed 's/<[^>]*>//g')
link=$(printf '%s' "$entry" | grep -o -m1 'rel="alternate" type="text/html" href="[^"]*"' | head -n1 | sed 's/.*href="//; s/"$//')
updated=$(printf '%s' "$entry" | grep -o -m1 '<updated>[^<]*</updated>' | head -n1 | sed 's/<[^>]*>//g')

[[ "$tag" =~ ^[A-Za-z0-9._+-]{1,40}$ ]] || exit 1
[[ "$link" =~ ^https://github\.com/anomalyco/blood/releases/[A-Za-z0-9._/+-]{1,100}$ ]] || exit 1
[[ "$updated" =~ ^[0-9T:Z+-]{1,40}$ ]] || updated=""

mkdir -p "$STATE_DIR"
# One widget per bar means several of these can run at once; the lock lets
# exactly one of them see the change and send the notification.
exec 9>"$STATE.lock"
flock 9
previous=$(cat "$STATE" 2>/dev/null || true)
[[ "$previous" =~ ^[A-Za-z0-9._+-]{1,40}$ ]] || previous=""
changed=0
if [ "$tag" != "$previous" ]; then
  printf '%s\n' "$tag" > "$STATE"
  [ -n "$previous" ] && changed=1
fi

local_version=$(read_local_version)

printf '%s\n%s\n%s\n%s\n%s\n%s\n' "$tag" "$link" "$updated" "$changed" "$previous" "$local_version"
