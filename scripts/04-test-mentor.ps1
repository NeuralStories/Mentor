#Requires -Version 5.1

param(
    [Parameter(Mandatory=$true)]
    [string]$FlowId,
    [string]$FlowiseHost = "localhost:12347"
)

$Url = "http://$FlowiseHost/api/v1/prediction/$FlowId"

# Questions relevant by job type
$questions = @(
    "Voy a instalar parquet laminado sobre suelo radiante. Qué debo revisar antes de empezar?",  # Parquet/Suelos
    "Estoy colocando una puerta nueva en una pared de yeso. Qué riesgos debo considerar?",       # Puertas
    "Necesito fabricar un mueble de carpintería con madera maciza. Qué checklist debo seguir?", # Muebles/Carpintería
    "Voy a tapizar un sofá antiguo. Qué precauciones tomar con el material?",                   # Tapicería
    "Iniciando una reforma de obra en una cocina. Qué medidas preventivas implementar?"       # Reformas/Obra
)

Write-Host "Testing MENTOR API with 5 questions..."
Write-Host "Target latency: < 30s per request"
Write-Host ""

for ($i = 0; $i -lt $questions.Length; $i++) {
    $question = $questions[$i]
    Write-Host "Question $($i+1): $question"

    $payload = @{
        question = $question
        streaming = $false
    } | ConvertTo-Json

    $start = Get-Date
    try {
        $response = Invoke-WebRequest -Uri $Url -Method Post -Body $payload -ContentType "application/json" -TimeoutSec 60 -ErrorAction Stop
        $end = Get-Date
        $latency = [math]::Round(($end - $start).TotalSeconds, 0)
        Write-Host "  Latency: ${latency}s"

        if ($response.StatusCode -ne 200) {
            Write-Host "  FAIL: HTTP $($response.StatusCode)"
            exit 1
        }

        if ($latency -ge 30) {
            Write-Host "  FAIL: Latency >= 30s"
            exit 1
        } else {
            Write-Host "  PASS"
        }
    } catch {
        Write-Host "  FAIL: $($_.Exception.Message)"
        exit 1
    }
    Write-Host ""
}

Write-Host "All tests passed. MENTOR API is ready."