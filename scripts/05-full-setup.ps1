#Requires -Version 5.1

Write-Host "Starting full setup..."

# 1. Ejecutar docker compose up -d
Set-Location mentor-mvp/
Write-Host "Starting Docker services..."
docker compose up -d

# 2. Esperar healthchecks
Write-Host "Waiting for services to be healthy..."
$healthy = $false
while (-not $healthy) {
    $psOutput = docker compose ps
    if ($psOutput | Select-String -Pattern "healthy") {
        $healthyCount = ($psOutput | Select-String -Pattern "healthy").Count
        if ($healthyCount -eq 3) {
            $healthy = $true
        }
    }
    if (-not $healthy) {
        Write-Host "Services not yet healthy, waiting..."
        Start-Sleep -Seconds 10
    }
}
Write-Host "All services are healthy."

Set-Location ../

# 3. Esperar auto-pull de modelos (Ollama init.sh)
Write-Host "Waiting for Ollama models to be pulled..."
$requiredModels = @("qwen2.5:14b", "phi4", "nomic-embed-text")
$modelsPulled = $false
while (-not $modelsPulled) {
    try {
        $response = Invoke-WebRequest -Uri "http://localhost:12345/api/tags" -ErrorAction Stop
        $modelsJson = $response.Content
        if ($modelsJson) {
            $models = $modelsJson | ConvertFrom-Json
            $modelNames = $models.models | ForEach-Object { $_.name }
            $allPresent = $true
            foreach ($model in $requiredModels) {
                if ($model -notin $modelNames) {
                    $allPresent = $false
                    break
                }
            }
            if ($allPresent) {
                $modelsPulled = $true
            }
        }
    } catch {
        # Ignore errors, keep waiting
    }
    if (-not $modelsPulled) {
        Write-Host "Models not yet pulled, waiting..."
        Start-Sleep -Seconds 10
    }
}
Write-Host "All required models are present."

# 4. Ejecutar seed (03-seed-chroma.ps1)
Write-Host "Running seed script..."
& .\scripts\03-seed-chroma.ps1

# 5. Ejecutar verificación (01-verify-infra.ps1 + 02-verify-models.ps1)
Write-Host "Running verification scripts..."
& .\mentor-mvp\scripts\01-verify-infra.ps1
& .\mentor-mvp\scripts\02-verify-models.ps1

Write-Host "Full setup completed successfully."