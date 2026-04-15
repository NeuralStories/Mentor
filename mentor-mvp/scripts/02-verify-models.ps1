#Requires -Version 5.1

param(
    [string]$OllamaUrl = "http://localhost:12345"
)

Write-Host "Checking Ollama models..."

try {
    $response = Invoke-WebRequest -Uri "$OllamaUrl/api/tags" -ErrorAction Stop
    $modelsJson = $response.Content
} catch {
    Write-Error "Error: Could not retrieve models from Ollama. Is the service running? $_"
    exit 1
}

if (-not $modelsJson) {
    Write-Host "No models found in Ollama."
} else {
    $models = $modelsJson | ConvertFrom-Json
    Write-Host "Found the following models:"
    foreach ($model in $models.models) {
        Write-Host $model.name
    }
}

Write-Host ""
Write-Host "Verifying required models..."

$requiredModels = @("qwen2.5:14b", "phi4", "nomic-embed-text")
$missing = $false

foreach ($requiredModel in $requiredModels) {
    $found = $models.models | Where-Object { $_.name -eq $requiredModel }
    if ($found) {
        Write-Host "✓ $requiredModel is present"
    } else {
        Write-Host "✗ $requiredModel is missing"
        $missing = $true
    }
}

if ($missing) {
    Write-Error "Error: Some required models are missing."
    exit 1
}

Write-Host ""
Write-Host "Testing /api/embed with nomic-embed-text..."

$embedPayload = @{
    model = "nomic-embed-text"
    prompt = "test text for embedding"
} | ConvertTo-Json

try {
    $embedResponse = Invoke-WebRequest -Uri "$OllamaUrl/api/embeddings" -Method Post -Body $embedPayload -ContentType "application/json" -ErrorAction Stop
    $embedData = $embedResponse.Content | ConvertFrom-Json
    if (-not $embedData.embedding) {
        Write-Error "Error: Invalid response from /api/embed"
        exit 1
    }
    Write-Host "✓ Embed test successful."
} catch {
    Write-Error "Error: Failed to test /api/embed $_"
    exit 1
}

Write-Host ""
Write-Host "Model verification completed."