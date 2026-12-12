#!/usr/bin/env bash
# Enrolls the API-owned Connected licensing identity. This wrapper never
# creates, parses, or edits installation keys, state, or credentials.
set -euo pipefail

usage() {
  printf '%s\n' \
    "Usage: ./activate.sh [--code-file PATH]" \
    "Without --code-file, paste the code at the hidden prompt. With it, the file must be" \
    "readable by you only (chmod 600); the code is passed on stdin, never as an argument." \
    "It is never accepted as a positional command argument."
}

CODE_FILE=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --code-file)
      CODE_FILE="${2:-}"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf 'Error: enrollment codes are not accepted in argv.\n' >&2
      usage >&2
      exit 2
      ;;
  esac
done

if [[ ! -f .env ]]; then
  printf 'Error: .env is missing. Copy .env.example and configure it first.\n' >&2
  exit 1
fi

if docker compose version >/dev/null 2>&1; then
  COMPOSE=(docker compose)
elif podman compose version >/dev/null 2>&1; then
  COMPOSE=(podman compose -f docker-compose.yml -f docker-compose.podman.yml)
else
  printf 'Error: Docker Compose or Podman Compose is required.\n' >&2
  exit 1
fi

if [[ -n "$CODE_FILE" ]]; then
  if [[ ! -f "$CODE_FILE" || -L "$CODE_FILE" ]]; then
    printf 'Error: enrollment code file does not exist or is a symlink.\n' >&2
    exit 1
  fi
  # The same rule licensectl applies: only the file's owner may read it.
  MODE="$(stat -c '%a' "$CODE_FILE" 2>/dev/null || stat -f '%Lp' "$CODE_FILE")"
  if (( (8#$MODE & 8#077) != 0 )); then
    printf 'Error: the enrollment code file must be readable by you only: chmod 600 %s\n' "$CODE_FILE" >&2
    exit 1
  fi
  # The code goes to licensectl on stdin. A bind-mounted file would be read inside the
  # container as uid 100, which can't read an operator's 0600 file on Linux (re-review
  # 2026-12-12, S-4). With -T there's no terminal, so licensectl reads one line from stdin.
  "${COMPOSE[@]}" run --rm --no-deps -T api licensectl enroll < "$CODE_FILE"
else
  "${COMPOSE[@]}" run --rm --no-deps api licensectl enroll
fi

printf '%s\n' \
  "Enrollment complete. The durable identity is in the licensing-state volume." \
  "Next: ${COMPOSE[*]} up -d" \
  "If CasePack is already running, it applies the enrollment within a minute."
