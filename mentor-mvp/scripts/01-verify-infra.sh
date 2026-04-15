#!/bin/sh
set -eu

OLLAMA_URL="${OLLAMA_HOST:-http://localhost:12345}"
FLOWISE_URL="${FLOWISE_HOST:-http://localhost:12347}"
CHROMA_URL="${CHROMA_URL:-http://localhost:12346}"

printf 'Checking containers...\n'
docker compose ps

printf '\nChecking Ollama...\n'
OLLAMA_BODY="$(curl -fsS "$OLLAMA_URL/")"
printf '%s\n' "$OLLAMA_BODY"

printf '\nChecking Flowise...\n'
FLOWISE_CODE="$(curl -s -o /dev/null -w '%{http_code}' "$FLOWISE_URL/")"
if [ "$FLOWISE_CODE" != "200" ] && [ "$FLOWISE_CODE" != "401" ]; then
  printf 'Flowise returned unexpected status: %s\n' "$FLOWISE_CODE" >&2
  exit 1
fi
printf 'Flowise HTTP status: %s\n' "$FLOWISE_CODE"

printf '\nChecking ChromaDB...\n'
CHROMA_CODE="$(curl -s -o /dev/null -w '%{http_code}' "$CHROMA_URL/api/v2/heartbeat")"
if [ "$CHROMA_CODE" != "200" ]; then
  printf 'ChromaDB returned unexpected status: %s\n' "$CHROMA_CODE" >&2
  exit 1
fi
printf 'ChromaDB HTTP status: %s\n' "$CHROMA_CODE"

printf 'Infrastructure verification completed.\n'
