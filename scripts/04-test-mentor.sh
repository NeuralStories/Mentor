#!/bin/bash

# Script to test 5 automated questions against Flowise Prediction API
# Usage: ./04-test-mentor.sh <FLOW_ID>
# FLOW_ID: Flowise chatflow ID
# FLOWISE_HOST: Environment variable, defaults to localhost:12347

if [ -z "$1" ]; then
  echo "Usage: $0 <FLOW_ID>"
  exit 1
fi

FLOW_ID=$1
FLOWISE_HOST=${FLOWISE_HOST:-localhost:12347}
URL="http://$FLOWISE_HOST/api/v1/prediction/$FLOW_ID"

# Questions relevant by job type
questions=(
  "Voy a instalar parquet laminado sobre suelo radiante. Qué debo revisar antes de empezar?"  # Parquet/Suelos
  "Estoy colocando una puerta nueva en una pared de yeso. Qué riesgos debo considerar?"       # Puertas
  "Necesito fabricar un mueble de carpintería con madera maciza. Qué checklist debo seguir?" # Muebles/Carpintería
  "Voy a tapizar un sofá antiguo. Qué precauciones tomar con el material?"                   # Tapicería
  "Iniciando una reforma de obra en una cocina. Qué medidas preventivas implementar?"       # Reformas/Obra
)

echo "Testing MENTOR API with 5 questions..."
echo "Target latency: < 30s per request"
echo ""

for i in "${!questions[@]}"; do
  question="${questions[$i]}"
  echo "Question $((i+1)): $question"
  
  payload="{\"question\":\"$question\",\"streaming\":false}"
  
  start=$(date +%s)
  response=$(curl -s -w "%{http_code}" -X POST "$URL" -H "Content-Type: application/json" -d "$payload")
  end=$(date +%s)
  
  latency=$((end - start))
  echo "  Latency: ${latency}s"
  
  if [ "$response" -ne 200 ]; then
    echo "  FAIL: HTTP $response"
    exit 1
  fi
  
  if [ $latency -ge 30 ]; then
    echo "  FAIL: Latency >= 30s"
    exit 1
  else
    echo "  PASS"
  fi
  echo ""
done

echo "All tests passed. MENTOR API is ready."