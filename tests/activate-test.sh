#!/usr/bin/env bash
# Tests activate.sh with a fake `docker` on PATH: the code must reach licensectl on stdin,
# never as an argument or a bind mount (re-review 2026-12-12, S-4).
# Run from the bundle root: bash tests/activate-test.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/bin" "$WORK/bundle"
cp "$ROOT/activate.sh" "$WORK/bundle/"
touch "$WORK/bundle/.env"

cat > "$WORK/bin/docker" <<'FAKE'
#!/usr/bin/env bash
if [[ "$1 $2" == "compose version" ]]; then exit 0; fi
printf '%s\n' "$*" > "$FAKE_LOG.argv"
cat > "$FAKE_LOG.stdin"
FAKE
chmod +x "$WORK/bin/docker"
export PATH="$WORK/bin:$PATH" FAKE_LOG="$WORK/call"

CODE="AbCdEfGhIjKlMnOpQrStUvWxYz0123456789_-abcde"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

(umask 077; printf '%s' "$CODE" > "$WORK/code")
(cd "$WORK/bundle" && ./activate.sh --code-file "$WORK/code" >/dev/null)
argv="$(cat "$WORK/call.argv")"
[[ "$argv" == *"run --rm --no-deps -T api licensectl enroll"* ]] || fail "unexpected command: $argv"
[[ "$argv" != *"-v "* ]] || fail "the code file is bind-mounted: $argv"
[[ "$argv" != *"$CODE"* ]] || fail "the code is in argv"
[[ "$(cat "$WORK/call.stdin")" == "$CODE" ]] || fail "the code didn't arrive on stdin"
echo "ok: --code-file sends the code on stdin"

rm -f "$WORK/call.argv"
chmod 640 "$WORK/code"
if (cd "$WORK/bundle" && ./activate.sh --code-file "$WORK/code" >/dev/null 2>&1); then
  fail "a group-readable code file was accepted"
fi
[[ ! -e "$WORK/call.argv" ]] || fail "compose ran for a group-readable file"
echo "ok: a group-readable code file is refused before compose runs"

ln -s "$WORK/code" "$WORK/link"
chmod 600 "$WORK/code"
if (cd "$WORK/bundle" && ./activate.sh --code-file "$WORK/link" >/dev/null 2>&1); then
  fail "a symlinked code file was accepted"
fi
echo "ok: a symlinked code file is refused"

if (cd "$WORK/bundle" && ./activate.sh "$CODE" >/dev/null 2>&1); then
  fail "a code in argv was accepted"
fi
echo "ok: a code as an argument is refused"
