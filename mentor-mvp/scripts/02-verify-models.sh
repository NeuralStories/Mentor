#!/bin/sh
set -eu

OLLAMA_URL="${OLLAMA_HOST:-http://localhost:12345}"

printf 'Checking Ollama models...\n'

# Get list of models from Ollama API
MODELS_JSON=$(curl -fsS "$OLLAMA_URL/api/tags")

if [ -z "$MODELS_JSON" ]; then
  printf 'Error: Could not retrieve models from Ollama. Is the service running?\n' >&2
  exit 1
fi

# Extract model names using a simple grep/sed approach to avoid dependency on jq if possible,
# but since we are in a shell environment, let's try to be robust.
# We'll use a regex to find the "name" field values in the JSON.
MODELS=$(echo "$MODELS_JSON" | grep -o '"name":"[^"]*' | sed 's/"name":"//')

if [ -z "$MODELS" ]; then
  printf 'No models found in Ollama.\n'
else
  printf 'Found the following models:\n'
  printf '%s\n' "$MODELS"
fi

printf '\nVerifying required models...\n'

REQUIRED_MODELS="qwen2.5:14b phi4 nomic-embed-text"
MISSING=false

for model in $REQUIRED_MODELS; do
  if echo "$MODELS" | grep -q "^$model$"; then
    printf '✓ %s is present\n' "$model"
  else
    printf '✗ %s is missing\n' "$model" >&2
    MISSING=true
  fi
done

if [ "$MISSING" = true ]; then
  printf 'Error: Some required models are missing.\n' >&2
  exit 1
fi

printf '\nTesting /api/embed with nomic-embed-text...\n'

EMBED_RESPONSE=$(curl -fsS -X POST "$OLLAMA_URL/api/embeddings" -H "Content-Type: application/json" -d '{"model":"nomic-embed-text","prompt":"test text for embedding"}')

if [ $? -ne 0 ]; then
  printf 'Error: Failed to test /api/embed\n' >&2
  exit 1
fi

# Check if response contains embeddings
if ! echo "$EMBED_RESPONSE" | grep -q '"embedding"'; then
  printf 'Error: Invalid response from /api/embed\n' >&2
  exit 1
fi

printf '✓ Embed test successful.\n'

printf '\nModel verification completed.\n'
