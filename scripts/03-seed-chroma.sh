#!/bin/bash

set -e  # Exit on any error

# Environment variables
CHROMA_URL="${CHROMA_URL:-http://localhost:12346}"
OLLAMA_HOST="${OLLAMA_HOST:-http://localhost:12345}"

echo "Using CHROMA_URL: $CHROMA_URL"
echo "Using OLLAMA_HOST: $OLLAMA_HOST"

# Paths
JSON_FILE="data/mentor_seed_v1.json"
COLLECTION_NAME="mentor_cases_v1"

# Function to check if collection exists
collection_exists() {
    if curl -s -o /dev/null -w "%{http_code}" "$CHROMA_URL/api/v1/collections/$COLLECTION_NAME" | grep -q "200"; then
        return 0
    else
        return 1
    fi
}

# Function to create collection
create_collection() {
    echo "Creating collection: $COLLECTION_NAME"
    response=$(curl -s -X POST "$CHROMA_URL/api/v1/collections" \
        -H "Content-Type: application/json" \
        -d "{\"name\": \"$COLLECTION_NAME\"}")
    if [[ $? -ne 0 ]]; then
        echo "Error creating collection: $response"
        exit 1
    fi
    echo "Collection created successfully"
}

# Check and create collection if needed
if ! collection_exists; then
    create_collection
else
    echo "Collection $COLLECTION_NAME already exists"
fi

# Read JSON and process each case
echo "Reading $JSON_FILE and upserting documents..."

jq -c '.[]' "$JSON_FILE" | while read -r case; do
    case_id=$(echo "$case" | jq -r '.case_id')
    body=$(echo "$case" | jq -r '.body')
    metadata=$(echo "$case" | jq -r 'del(.case_id, .body)')

    echo "Processing case: $case_id"

    # Generate embedding
    embed_response=$(curl -s -X POST "$OLLAMA_HOST/api/embed" \
        -H "Content-Type: application/json" \
        -d "{\"model\": \"nomic-embed-text\", \"prompt\": \"$body\"}")

    if [[ $? -ne 0 ]] || [[ -z "$embed_response" ]]; then
        echo "Error generating embedding for $case_id"
        exit 1
    fi

    embedding=$(echo "$embed_response" | jq -r '.embedding')

    # Prepare payload for single upsert
    payload=$(jq -n \
        --arg id "$case_id" \
        --argjson embedding "$embedding" \
        --argjson metadata "$metadata" \
        --arg document "$body" \
        '{ids: [$id], embeddings: [$embedding], metadatas: [$metadata], documents: [$document]}')

    # Upsert single document to ChromaDB
    upsert_response=$(curl -s -X POST "$CHROMA_URL/api/v1/collections/$COLLECTION_NAME/add" \
        -H "Content-Type: application/json" \
        -d "$payload")

    if [[ $? -ne 0 ]]; then
        echo "Error upserting document $case_id: $upsert_response"
        exit 1
    fi

    echo "Upserted $case_id successfully"
done

# Verify count
echo "Verifying final count..."
count_response=$(curl -s "$CHROMA_URL/api/v1/collections/$COLLECTION_NAME/count")

if [[ $? -ne 0 ]]; then
    echo "Error getting count: $count_response"
    exit 1
fi

count=$(echo "$count_response" | jq -r '.')

if [[ "$count" -eq 20 ]]; then
    echo "Success: Collection has $count documents"
else
    echo "Error: Expected 20 documents, found $count"
    exit 1
fi

echo "Script completed successfully"