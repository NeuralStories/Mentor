#!/bin/sh
set -eu

# Ensure curl is available
if ! command -v curl >/dev/null 2>&1; then
  apt-get update
  apt-get install -y curl
fi

# Start ollama serve in background
ollama serve &
OLLAMA_PID=$!

# Wait for ollama to be ready by polling /api/tags
echo "Waiting for Ollama to be ready..."
until curl -s http://localhost:11434/api/tags >/dev/null; do
  sleep 1
done
echo "Ollama is ready!"

# Pull required models
echo "Pulling models: qwen2.5:14b, phi4, nomic-embed-text"
ollama pull qwen2.5:14b
ollama pull phi4
ollama pull nomic-embed-text
echo "All models pulled successfully!"

# Wait for the background ollama serve process to finish
wait $OLLAMA_PID