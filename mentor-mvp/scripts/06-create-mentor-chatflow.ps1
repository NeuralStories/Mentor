[CmdletBinding()]
param(
    [string]$BaseUrl = 'http://localhost:12347',
    [string]$Name = 'MENTOR',
    [string]$Description = 'Asistente preventivo para trabajadores de Decoraciones Egea',
    [string]$ApiKey = $env:FLOWISE_API_KEY
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

if ([string]::IsNullOrWhiteSpace($ApiKey)) {
    throw 'Falta la API key. Pasa -ApiKey o define FLOWISE_API_KEY en el entorno.'
}

$projectRoot = Split-Path -Parent (Split-Path -Parent $PSCommandPath)
$templatePath = Join-Path $projectRoot 'flowise\config\mentor-chatflow.api.json'

if (-not (Test-Path -LiteralPath $templatePath -PathType Leaf)) {
    throw "No se encontro la plantilla: $templatePath"
}

$headers = @{
    Authorization = "Bearer $ApiKey"
}

$chatflowsUrl = "$($BaseUrl.TrimEnd('/'))/api/v1/chatflows"

function Write-Info {
    param([string]$Message)
    Write-Host "[INFO] $Message" -ForegroundColor Cyan
}

function Get-ChatflowList {
    $response = Invoke-RestMethod -Method Get -Uri $chatflowsUrl -Headers $headers -ContentType 'application/json'
    if ($response -is [System.Array]) {
        return @($response)
    }
    if ($response.PSObject.Properties.Name -contains 'value') {
        return @($response.value)
    }
    return @($response)
}

Write-Info 'Consultando chatflows existentes...'
$existing = Get-ChatflowList | Where-Object { $_.name -eq $Name } | Select-Object -First 1

if ($existing) {
    Write-Host "FLOW_ID=$($existing.id)"
    Write-Host "NAME=$($existing.name)"
    Write-Host 'STATUS=existing'
    exit 0
}

Write-Info 'Creando chatflow base MENTOR...'
$payload = Get-Content -LiteralPath $templatePath -Raw | ConvertFrom-Json
$payload.name = $Name

if ($payload.PSObject.Properties.Name -contains 'description') {
    $payload.description = $Description
} else {
    $payload | Add-Member -NotePropertyName description -NotePropertyValue $Description
}

$body = $payload | ConvertTo-Json -Depth 20 -Compress
$created = Invoke-RestMethod -Method Post -Uri $chatflowsUrl -Headers $headers -ContentType 'application/json' -Body $body

Write-Host "FLOW_ID=$($created.id)"
Write-Host "NAME=$($created.name)"
Write-Host 'STATUS=created'
