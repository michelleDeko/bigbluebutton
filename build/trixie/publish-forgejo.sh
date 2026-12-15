#!/bin/bash
# Uploads artifacts/*.deb to the Debian package registry of a Forgejo (or Gitea)
# instance. Forgejo builds and signs the APT repository itself:
#
#   deb [signed-by=…] <FORGEJO_URL>/api/packages/<owner>/debian <suite> <component>
#   key: <FORGEJO_URL>/api/packages/<owner>/debian/repository.key
#
#   FORGEJO_URL=https://forgejo.example.org FORGEJO_OWNER=me build/trixie/publish-forgejo.sh
#
# Environment:
#   FORGEJO_URL         base URL of the instance (required), e.g. http://127.0.0.1:3000
#   FORGEJO_OWNER       user or organization that owns the packages (required)
#   FORGEJO_USER        login the token belongs to (default: FORGEJO_OWNER)
#   FORGEJO_TOKEN_FILE  file with an access token with write:package
#                       (default: .forgejo-token in the repository root)
#   SUITE               distribution (default: bigbluebutton-trixie)
#   COMPONENT           component (default: main)
#
# A package whose version is already in the registry is skipped (Forgejo answers
# 409): build with a new VERSION_SUFFIX, or delete the old version, to replace it.

set -euo pipefail
cd "$(dirname "$0")/../.."

: "${FORGEJO_URL:?set FORGEJO_URL}"
: "${FORGEJO_OWNER:?set FORGEJO_OWNER}"
FORGEJO_USER="${FORGEJO_USER:-$FORGEJO_OWNER}"
FORGEJO_TOKEN_FILE="${FORGEJO_TOKEN_FILE:-$PWD/.forgejo-token}"
SUITE="${SUITE:-bigbluebutton-trixie}"
COMPONENT="${COMPONENT:-main}"

[ -s "$FORGEJO_TOKEN_FILE" ] || { echo "no token in $FORGEJO_TOKEN_FILE" >&2; exit 1; }
if [ -n "$(find "$FORGEJO_TOKEN_FILE" -perm /077 2>/dev/null)" ]; then
  echo "warning: $FORGEJO_TOKEN_FILE is readable by others (chmod 600 it)" >&2
fi

shopt -s nullglob
debs=(artifacts/*.deb)
[ ${#debs[@]} -gt 0 ] || { echo "no packages in artifacts/" >&2; exit 1; }

url="${FORGEJO_URL%/}/api/packages/${FORGEJO_OWNER}/debian/pool/${SUITE}/${COMPONENT}/upload"
token=$(tr -d '[:space:]' < "$FORGEJO_TOKEN_FILE")
uploaded=0 skipped=0 failed=0
for deb in "${debs[@]}"; do
  # the credentials go to curl on stdin, so they are on no command line
  code=$(printf 'user = "%s:%s"\n' "$FORGEJO_USER" "$token" \
    | curl -sS -K - -o /tmp/publish-forgejo.$$ -w '%{http_code}' --upload-file "$deb" "$url" || true)
  case "$code" in
    201) echo "uploaded  $(basename "$deb")"; uploaded=$((uploaded + 1)) ;;
    409) echo "skipped   $(basename "$deb") (this version is already there)"; skipped=$((skipped + 1)) ;;
    *)   echo "FAILED    $(basename "$deb"): HTTP $code $(head -c 300 /tmp/publish-forgejo.$$ 2>/dev/null)" >&2; failed=$((failed + 1)) ;;
  esac
done
rm -f /tmp/publish-forgejo.$$
token=""

echo "uploaded $uploaded, skipped $skipped, failed $failed"
echo "repository: ${FORGEJO_URL%/}/api/packages/${FORGEJO_OWNER}/debian ${SUITE} ${COMPONENT}"
[ "$failed" -eq 0 ]
