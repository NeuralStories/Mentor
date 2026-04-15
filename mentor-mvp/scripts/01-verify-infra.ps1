#Requires -Version 5.1

param(
    [string]$OllamaUrl = "http://localhost:12345",
    [string]$FlowiseUrl = "http://localhost:12347",
    [string]$ChromaUrl = "http://localhost:12346"
)

Write-Host "Checking containers..."
docker compose ps

Write-Host ""
Write-Host "Checking Ollama..."
try {
    $ollamaResponse = Invoke-WebRequest -Uri $OllamaUrl -ErrorAction Stop
    Write-Host $ollamaResponse.Content
} catch {
    Write-Error "Failed to check Ollama: $_"
    exit 1
}

Write-Host ""
Write-Host "Checking Flowise..."
try {
    $flowiseResponse = Invoke-WebRequest -Uri $FlowiseUrl -Method Head -ErrorAction Stop
    $statusCode = $flowiseResponse.StatusCode
    if ($statusCode -ne 200 -and $statusCode -ne 401) {
        Write-Error "Flowise returned unexpected status: $statusCode"
        exit 1
    }
    Write-Host "Flowise HTTP status: $statusCode"
} catch {
    Write-Error "Failed to check Flowise: $_"
    exit 1
}

Write-Host ""
Write-Host "Checking ChromaDB..."
try {
    $chromaResponse = Invoke-WebRequest -Uri "$ChromaUrl/api/v2/heartbeat" -Method Head -ErrorAction Stop
    $statusCode = $chromaResponse.StatusCode
    if ($statusCode -ne 200) {
        Write-Error "ChromaDB returned unexpected status: $statusCode"
        exit 1
    }
    Write-Host "ChromaDB HTTP status: $statusCode"
} catch {
    Write-Error "Failed to check ChromaDB: $_"
    exit 1
}

Write-Host "Infrastructure verification completed."