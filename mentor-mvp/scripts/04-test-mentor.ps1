[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$FlowId,

    [string]$BaseUrl = 'http://localhost:12347',

    [int]$TimeoutSeconds = 60,

    [string]$ApiKey = $env:FLOWISE_API_KEY
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Write-Info {
    param([string]$Message)
    Write-Host "[INFO] $Message" -ForegroundColor Cyan
}

function Write-Pass {
    param([string]$Message)
    Write-Host "[PASS] $Message" -ForegroundColor Green
}

function Write-Fail {
    param([string]$Message)
    Write-Host "[FAIL] $Message" -ForegroundColor Red
}

function Write-Warn {
    param([string]$Message)
    Write-Host "[WARN] $Message" -ForegroundColor Yellow
}

function Get-ResponseText {
    param([object]$Response)

    if ($null -eq $Response) {
        return ''
    }

    if ($Response -is [string]) {
        return $Response
    }

    foreach ($propertyName in @('text', 'answer', 'response', 'result', 'output')) {
        if ($Response.PSObject.Properties.Name -contains $propertyName) {
            $value = $Response.$propertyName
            if ($value) {
                return [string]$value
            }
        }
    }

    return ($Response | ConvertTo-Json -Depth 10)
}

function Test-ResponseShape {
    param([string]$Text)

    $checks = @(
        @{ Name = 'Incluye riesgos'; Pattern = '(?i)riesgos?' },
        @{ Name = 'Incluye casos historicos'; Pattern = '(?i)casos? histor' },
        @{ Name = 'Incluye checklist'; Pattern = '(?i)checklist' },
        @{ Name = 'Parece responder en espanol'; Pattern = '(?i)\b(el|la|los|las|para|antes|riesgo|caso)\b' }
    )

    $allPassed = $true
    foreach ($check in $checks) {
        if ($Text -match $check.Pattern) {
            Write-Pass $check.Name
        } else {
            Write-Fail $check.Name
            $allPassed = $false
        }
    }

    return $allPassed
}

function Get-ChatflowDefinition {
    if ([string]::IsNullOrWhiteSpace($ApiKey)) {
        return $null
    }

    $headers = @{
        Authorization = "Bearer $ApiKey"
    }

    $chatflowUrl = "$($BaseUrl.TrimEnd('/'))/api/v1/chatflows/$FlowId"
    return Invoke-RestMethod -Method Get -Uri $chatflowUrl -Headers $headers -TimeoutSec $TimeoutSeconds
}

function Test-ChatflowReady {
    $chatflow = Get-ChatflowDefinition
    if ($null -eq $chatflow) {
        Write-Warn 'Sin API key no puedo validar la definicion del chatflow antes del test.'
        return $true
    }

    if (-not $chatflow.flowData) {
        Write-Fail 'El chatflow no tiene flowData.'
        return $false
    }

    $flowData = $chatflow.flowData | ConvertFrom-Json
    $nodeCount = @($flowData.nodes).Count
    $edgeCount = @($flowData.edges).Count

    if ($nodeCount -eq 0) {
        Write-Fail 'El chatflow esta vacio: no tiene nodos. Abre Flowise y configura el canvas antes de ejecutar pruebas.'
        return $false
    }

    Write-Pass "Chatflow con $nodeCount nodo(s) y $edgeCount conexion(es)"
    return $true
}

$tests = @(
    'Voy a instalar papel pintado en una pared con humedad residual. Que riesgos debo revisar antes de empezar?',
    'Tenemos un retranqueo irregular en cortinas motorizadas. Que comprobaciones previas debo hacer para evitar un fallo de montaje?',
    'Un cliente quiere lacado rapido sobre una superficie ya tratada, pero no sabemos el producto anterior. Como lo enfoco sin cometer errores?',
    'Que casos historicos similares deberia revisar antes de un montaje con perfiles de aluminio en obra con mediciones ajustadas?',
    'Hazme un checklist operativo antes de empezar una instalacion delicada en casa de un cliente.'
)

$predictionUrl = "$($BaseUrl.TrimEnd('/'))/api/v1/prediction/$FlowId"
Write-Info "Probando chatflow en $predictionUrl"

if (-not (Test-ChatflowReady)) {
    exit 1
}

$overallPass = $true
$testIndex = 0

foreach ($question in $tests) {
    $testIndex++
    Write-Host ''
    Write-Info "Test $testIndex/$($tests.Count)"
    Write-Host $question

    $body = @{
        question = $question
        streaming = $false
        history = @()
        overrideConfig = @{
            sessionId = "mentor-test-$testIndex"
        }
    } | ConvertTo-Json -Depth 10

    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

    try {
        $response = Invoke-RestMethod -Method Post -Uri $predictionUrl -ContentType 'application/json' -Body $body -TimeoutSec $TimeoutSeconds
        $stopwatch.Stop()
        $text = Get-ResponseText -Response $response

        if ([string]::IsNullOrWhiteSpace($text)) {
            Write-Fail 'Respuesta vacia'
            $overallPass = $false
            continue
        }

        Write-Pass "Respuesta recibida en $([math]::Round($stopwatch.Elapsed.TotalSeconds, 2))s"
        if ($stopwatch.Elapsed.TotalSeconds -le 30) {
            Write-Pass 'Latencia dentro del objetivo (<30s)'
        } else {
            Write-Fail 'Latencia fuera del objetivo (<30s)'
            $overallPass = $false
        }

        if (-not (Test-ResponseShape -Text $text)) {
            $overallPass = $false
        }

        Write-Host ''
        Write-Host 'Respuesta resumida:' -ForegroundColor Yellow
        Write-Host ($text.Substring(0, [Math]::Min(700, $text.Length)))
    } catch {
        $stopwatch.Stop()
        $errorMessage = $_.Exception.Message
        if ($_.Exception.Response) {
            try {
                $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
                $responseBody = $reader.ReadToEnd()
                if (-not [string]::IsNullOrWhiteSpace($responseBody)) {
                    $errorMessage = "$errorMessage | Body: $responseBody"
                }
            } catch {
            }
        }
        Write-Fail "Error invocando Prediction API: $errorMessage"
        $overallPass = $false
    }
}

Write-Host ''
if ($overallPass) {
    Write-Pass 'Suite completada correctamente'
    exit 0
}

Write-Fail 'La suite detecto incidencias'
exit 1
