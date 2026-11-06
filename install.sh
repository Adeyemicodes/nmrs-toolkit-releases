#!/usr/bin/env bash
# First install of NMRS Toolkit on Ubuntu, in one pasted line:
#
#   wget -qO- https://raw.githubusercontent.com/Adeyemicodes/nmrs-toolkit-releases/HEAD/install.sh | bash
#
# Reads the published release's manifest.json, downloads the .deb it names,
# checks the download against the manifest's SHA-256 and installs it with apt
# (one password prompt). Run again to repair or reinstall. Later updates come
# through the app itself (Install & restart), which also checks the signature.
#
# The copy that runs lives in the root of nmrs-toolkit-releases; the source is
# deploy/linux/install.sh in the toolkit repo.

set -euo pipefail

REPO="Adeyemicodes/nmrs-toolkit-releases"
MANIFEST_URL="https://github.com/$REPO/releases/latest/download/manifest.json"

say()  { printf '%s\n' "$*"; }
fail() { printf '\nNMRS Toolkit was NOT installed: %s\n' "$*" >&2; exit 1; }

# Everything is inside main, so a download cut short never runs half a script.
main() {
  [ "$(uname -s)" = "Linux" ] || fail "this installer is for Ubuntu. On Windows, run Setup.exe."
  command -v apt-get >/dev/null || fail "apt-get not found (this installer is for Ubuntu)."
  command -v dpkg >/dev/null && [ "$(dpkg --print-architecture)" = "amd64" ] \
    || fail "this PC is not 64-bit Intel/AMD (amd64)."
  command -v python3 >/dev/null || fail "python3 not found."
  local get
  if command -v wget >/dev/null; then get="wget -q -O"
  elif command -v curl >/dev/null; then get="curl -fsSL -o"
  else fail "neither wget nor curl is installed."
  fi

  tmp="$(mktemp -d)"     # global: the EXIT trap runs after main returns
  trap 'rm -rf "$tmp"' EXIT
  chmod 755 "$tmp"     # apt's download user must be able to read the .deb

  say "Checking the latest NMRS Toolkit release..."
  $get "$tmp/manifest.json" "$MANIFEST_URL" \
    || fail "could not reach GitHub. Check the internet connection and try again."

  local info version url sha
  info="$(python3 -I - "$tmp/manifest.json" <<'PY'
import json, re, sys
try:
    m = json.load(open(sys.argv[1], encoding="utf-8"))
    a = m["assets"]["linux"]
    v, url, sha = str(m["version"]), a["url"], a["sha256"].lower()
except Exception:
    sys.exit(1)
if not (re.fullmatch(r"[0-9][0-9A-Za-z.+~-]*", v) and re.fullmatch(r"[0-9a-f]{64}", sha)
        and re.fullmatch(r"https://github\.com/Adeyemicodes/nmrs-toolkit-releases/"
                         r"releases/download/[^/\s]+/[^/\s]+\.deb", url)):
    sys.exit(1)
print(v, url, sha)
PY
)" || fail "the release information is missing or malformed. Tell the toolkit admin."
  read -r version url sha <<<"$info"

  local deb="$tmp/${url##*/}"
  say "Downloading NMRS Toolkit $version..."
  $get "$deb" "$url" || fail "the download failed. Check the internet connection and try again."
  chmod 644 "$deb"

  say "Checking the download..."
  [ "$(sha256sum "$deb" | cut -d' ' -f1)" = "$sha" ] \
    || fail "the download does not match the published release (damaged or tampered). Try again."

  say "Installing (enter this PC's password if asked; nothing shows while you type)..."
  sudo apt-get install -y "$deb" </dev/null \
    || fail "apt could not install the package (see the messages above)."

  local now
  now="$(dpkg-query -W -f='${Version}' nmrs-toolkit 2>/dev/null || true)"
  [ "$now" = "$version" ] || fail "apt finished but version '$version' is not installed (found '${now:-none}')."
  say ""
  say "Installed NMRS Toolkit $version. Open it from the applications menu (search \"NMRS\")."
}

main "$@"
