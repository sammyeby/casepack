#!/usr/bin/env bash
# Every infrastructure image in the compose files is pinned by digest, so an install runs the
# bytes its release was verified with even if a tag is pushed again. CasePack's own images
# follow CASEPACK_API_VERSION and CASEPACK_SPA_VERSION; compatibility.yaml lists their digests.
# Run from the bundle root: bash tests/images-pinned-test.sh
set -euo pipefail

cd "$(dirname "$0")/.."
status=0
while IFS= read -r line; do
  ref="${line#*image: }"
  case "$ref" in
    ghcr.io/sammyeby/casepack-api:\$\{CASEPACK_API_VERSION*|ghcr.io/sammyeby/casepack-spa:\$\{CASEPACK_SPA_VERSION*) continue ;;
  esac
  if [[ "$ref" != *@sha256:* ]]; then
    printf 'FAIL: not pinned by digest: %s\n' "$line" >&2
    status=1
  fi
done < <(grep -H -E '^\s+image:' docker-compose*.yml)

# The images compatibility.yaml lists carry digests too.
if grep -E '^\s+- [a-z0-9.-]+/' compatibility.yaml | grep -v '@sha256:' >&2; then
  echo 'FAIL: compatibility.yaml lists an image without a digest' >&2
  status=1
fi

[[ $status -eq 0 ]] && echo "ok: every infrastructure image is pinned by digest"
exit $status
