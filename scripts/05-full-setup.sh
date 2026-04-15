#!/bin/bash

set -e

echo "Starting full setup..."

# 1. Ejecutar docker compose up -d
cd mentor-mvp/
echo "Starting Docker services..."
docker compose up -d

# 2. Esperar healthchecks
echo "Waiting for services to be healthy..."
while true; do
    if docker compose ps | grep -q "healthy"; then
        # Check if all three services are healthy
        healthy_count=$(docker compose ps | grep "healthy" | wc -l)
        if [ "$healthy_count" -eq 3 ]; then
            break
        fi
    fi
    echo "Services not yet healthy, waiting..."
    sleep 10
done
echo "All services are healthy."

cd ../

# 3. Esperar auto-pull de modelos (Ollama init.sh)
echo "Waiting for Ollama models to be pulled..."
REQUIRED_MODELS="qwen2.5:14b phi4 nomic-embed-text"
while true; do
    MODELS_JSON=$(curl -s http://localhost:12345/api/tags 2>/dev/null)
    if [ -n "$MODELS_JSON" ]; then
        MODELS=$(echo "$MODELS_JSON" | grep -o '"name":"[^"]*' | sed 's/"name":"//')
        all_present=true
        for model in $REQUIRED_MODELS; do
            if ! echo "$MODELS" | grep -q "^$model$"; then
                all_present=false
                break
            fi
        done
        if $all_present; then
            break
        fi
    fi
    echo "Models not yet pulled, waiting..."
    sleep 10
done
echo "All required models are present."

# 4. Ejecutar seed (03-seed-chroma.sh)
echo "Running seed script..."
./scripts/03-seed-chroma.sh

# 5. Ejecutar verificación (01-verify-infra.sh + 02-verify-models.sh)
echo "Running verification scripts..."
./mentor-mvp/scripts/01-verify-infra.sh
./mentor-mvp/scripts/02-verify-models.sh

echo "Full setup completed successfully."