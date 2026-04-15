[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$script:ProjectRoot = Split-Path -Parent $PSCommandPath

function Write-Log {
    param([string]$Message)
    $timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    Write-Host "[$timestamp] $Message" -ForegroundColor Blue
}

function Write-Success {
    param([string]$Message)
    Write-Host "[OK] $Message" -ForegroundColor Green
}

function Write-WarningMessage {
    param([string]$Message)
    Write-Host "[WARN] $Message" -ForegroundColor Yellow
}

function Write-ErrorMessage {
    param([string]$Message)
    Write-Host "[ERR] $Message" -ForegroundColor Red
}

function Require-Command {
    param(
        [string]$Name,
        [string]$InstallHint
    )

    if (-not (Get-Command $Name -ErrorAction SilentlyContinue)) {
        throw "Comando '$Name' no encontrado. Instalar $InstallHint"
    }
}

function Test-PortFree {
    param([int]$Port)

    $listeners = [System.Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners()
    return -not ($listeners | Where-Object { $_.Port -eq $Port })
}

function Invoke-DockerCompose {
    param(
        [Parameter(ValueFromRemainingArguments = $true)]
        [string[]]$Arguments
    )

    $output = & docker compose @Arguments 2>&1
    $exitCode = $LASTEXITCODE

    if ($exitCode -ne 0) {
        $message = if ($output) { ($output | Out-String).Trim() } else { 'docker compose devolvió un error sin salida.' }
        throw $message
    }

    return $output
}

function Test-ServiceRunning {
    param([string]$ServiceName)

    $psOutput = Invoke-DockerCompose ps $ServiceName
    return ($psOutput | Out-String) -match '(healthy|running|Up)'
}

function Wait-ForService {
    param(
        [string]$ServiceName,
        [int]$MaxAttempts = 60,
        [int]$DelaySeconds = 5
    )

    for ($attempt = 1; $attempt -le $MaxAttempts; $attempt++) {
        if (Test-ServiceRunning -ServiceName $ServiceName) {
            Write-Success "Servicio $ServiceName operativo"
            return
        }

        Write-Log "Esperando $ServiceName... (intento $attempt/$MaxAttempts)"
        Start-Sleep -Seconds $DelaySeconds
    }

    Write-ErrorMessage "Timeout esperando healthcheck de $ServiceName"
    Invoke-DockerCompose logs $ServiceName | Out-Host
    throw "Servicio $ServiceName no alcanzó estado healthy/running."
}

function Invoke-InfraVerification {
    $ollamaUrl = if ($env:OLLAMA_HOST) { $env:OLLAMA_HOST } else { 'http://localhost:12345' }
    $flowiseUrl = if ($env:FLOWISE_HOST) { $env:FLOWISE_HOST } else { 'http://localhost:12347' }
    $chromaUrl = if ($env:CHROMA_URL) { $env:CHROMA_URL } else { 'http://localhost:12346' }

    Write-Log 'Verificando contenedores...'
    Invoke-DockerCompose ps | Out-Host

    Write-Log 'Verificando Ollama...'
    $ollamaResponse = Invoke-WebRequest -Uri "$ollamaUrl/" -UseBasicParsing
    if ($ollamaResponse.StatusCode -lt 200 -or $ollamaResponse.StatusCode -ge 300) {
        throw "Ollama devolvió HTTP $($ollamaResponse.StatusCode)"
    }
    Write-Success 'Ollama responde correctamente'

    Write-Log 'Verificando Flowise...'
    try {
        $flowiseResponse = Invoke-WebRequest -Uri "$flowiseUrl/" -UseBasicParsing
        $flowiseCode = $flowiseResponse.StatusCode
    } catch {
        if ($_.Exception.Response) {
            $flowiseCode = [int]$_.Exception.Response.StatusCode
        } else {
            throw
        }
    }

    if ($flowiseCode -notin @(200, 401)) {
        throw "Flowise devolvió HTTP $flowiseCode"
    }
    Write-Success "Flowise responde con HTTP $flowiseCode"

    Write-Log 'Verificando ChromaDB...'
    $chromaResponse = Invoke-WebRequest -Uri "$chromaUrl/api/v2/heartbeat" -UseBasicParsing
    if ($chromaResponse.StatusCode -ne 200) {
        throw "ChromaDB devolvió HTTP $($chromaResponse.StatusCode)"
    }
    Write-Success 'ChromaDB responde correctamente'
}

function Test-RequiredModels {
    $ollamaUrl = if ($env:OLLAMA_HOST) { $env:OLLAMA_HOST } else { 'http://localhost:12345' }
    $requiredModels = @('qwen2.5:14b', 'phi4', 'nomic-embed-text')

    Write-Log 'Consultando modelos en Ollama...'
    $modelsResponse = Invoke-RestMethod -Uri "$ollamaUrl/api/tags" -Method Get
    $models = @($modelsResponse.models | ForEach-Object { $_.name })

    if (-not $models) {
        throw 'No se encontraron modelos en Ollama.'
    }

    Write-Host ($models -join [Environment]::NewLine)

    $missingModels = @($requiredModels | Where-Object { $_ -notin $models })
    if ($missingModels.Count -gt 0) {
        throw "Faltan modelos requeridos: $($missingModels -join ', ')"
    }

    Write-Success 'Modelos requeridos presentes'

    Write-Log 'Probando embeddings con nomic-embed-text...'
    $embedBody = @{
        model  = 'nomic-embed-text'
        prompt = 'test text for embedding'
    } | ConvertTo-Json -Compress

    $embedResponse = Invoke-RestMethod -Uri "$ollamaUrl/api/embeddings" -Method Post -ContentType 'application/json' -Body $embedBody
    if (-not $embedResponse.embedding) {
        throw 'La respuesta de embeddings no contiene "embedding".'
    }

    Write-Success 'Prueba de embeddings correcta'
}

function Wait-ForModels {
    param(
        [int]$MaxAttempts = 120,
        [int]$DelaySeconds = 5
    )

    for ($attempt = 1; $attempt -le $MaxAttempts; $attempt++) {
        try {
            Test-RequiredModels
            return
        } catch {
            Write-Log "Esperando modelos... (intento $attempt/$MaxAttempts)"
            if ($attempt -eq $MaxAttempts) {
                throw
            }
            Start-Sleep -Seconds $DelaySeconds
        }
    }
}

function Stop-Stack {
    try {
        Write-Log 'Deteniendo servicios...'
        & docker compose down | Out-Host
    } catch {
        Write-WarningMessage "No se pudo detener el stack: $($_.Exception.Message)"
    }
}

Push-Location $script:ProjectRoot

try {
    Write-Log '=== VERIFICACIONES PREVIAS ==='

    Require-Command -Name 'docker' -InstallHint 'Docker Desktop'

    try {
        Invoke-DockerCompose version | Out-Null
    } catch {
        throw 'Docker Compose no está disponible desde el CLI de Docker.'
    }

    # Check if Docker daemon is running
    try {
        & docker version | Out-Null
    } catch {
        throw 'Docker daemon no está ejecutándose. Inicie Docker Desktop.'
    }

    $requiredFiles = @(
        'docker-compose.yml',
        '.env',
        'scripts/01-verify-infra.ps1',
        'scripts/02-verify-models.ps1',
        'ollama/scripts/init.sh'
    )

    foreach ($relativePath in $requiredFiles) {
        $fullPath = Join-Path $script:ProjectRoot $relativePath
        if (-not (Test-Path -LiteralPath $fullPath -PathType Leaf)) {
            throw "Archivo requerido faltante: $relativePath"
        }
    }
    Write-Success 'Archivos requeridos presentes'

    foreach ($port in @(12345, 12346, 12347)) {
        if (-not (Test-PortFree -Port $port)) {
            throw "Puerto $port está ocupado"
        }
    }
    Write-Success 'Puertos requeridos libres'

    $driveName = (Get-Item -LiteralPath $script:ProjectRoot).PSDrive.Name
    $freeSpaceBytes = (Get-PSDrive -Name $driveName).Free
    if ($freeSpaceBytes -lt 20GB) {
        throw 'Espacio insuficiente en disco (<20GB disponibles)'
    }
    Write-Success 'Espacio en disco suficiente'

    Write-Log ''
    Write-Log '=== INICIANDO DESPLIEGUE ==='

    Write-Log 'Paso 1: Limpiando contenedores previos...'
    try { & docker compose down --remove-orphans *> $null } catch {}
    try { & docker system prune -f *> $null } catch {}
    Write-Success 'Contenedores previos limpiados'

    Write-Log 'Paso 2: Iniciando servicios Docker...'
    Invoke-DockerCompose up -d | Out-Host

    Write-Log 'Esperando arranque inicial de servicios...'
    Start-Sleep -Seconds 10

    $composePs = Invoke-DockerCompose ps
    if (($composePs | Out-String) -notmatch 'Up|running|healthy') {
        Write-ErrorMessage 'Servicios no iniciaron correctamente'
        Invoke-DockerCompose logs | Out-Host
        throw 'docker compose up no dejó servicios operativos.'
    }
    Write-Success 'Servicios Docker iniciados'

    Write-Log 'Paso 3: Esperando healthchecks...'
    foreach ($service in @('chromadb', 'ollama', 'flowise')) {
        Wait-ForService -ServiceName $service
    }

    Write-Log 'Paso 4: Verificando descarga de modelos...'
    Wait-ForModels
    Write-Success 'Modelos descargados y verificados'

    Write-Log 'Paso 5: Ejecutando verificaciones finales...'
    Invoke-InfraVerification
    Test-RequiredModels
    Write-Success 'Verificaciones finales exitosas'

    $seedScript = Join-Path $script:ProjectRoot '../scripts/03-seed-chroma.ps1'
    $seedData = Join-Path $script:ProjectRoot '../data/mentor_seed_v1.json'
    if ((Test-Path -LiteralPath $seedScript -PathType Leaf) -and (Test-Path -LiteralPath $seedData -PathType Leaf)) {
        Write-Log 'Paso 5: Poblando ChromaDB con datos seed...'
        & $seedScript
        Write-Success 'ChromaDB poblado exitosamente'
    } else {
        Write-WarningMessage 'Se omite el seed de ChromaDB porque faltan scripts/datos.'
    }

    Write-Log ''
    Write-Log '=== DESPLIEGUE COMPLETADO EXITOSAMENTE ==='
    Write-Success 'MENTOR MVP listo para usar'

    Write-Host ''
    Write-Host '=========================================='
    Write-Host 'SIGUIENTES PASOS MANUALES:'
    Write-Host '=========================================='
    Write-Host ''
    Write-Host '1. ACCEDER A FLOWISE:'
    Write-Host '   URL: http://localhost:12347'
    Write-Host '   Usuario: mentor_admin'
    Write-Host '   Password: M3nt0r_Pr0d_2026!Secure'
    Write-Host ''
    Write-Host '2. CONFIGURAR CHATFLOW:'
    Write-Host '   - Crear chatflow ''MENTOR'''
    Write-Host '   - Seguir CHATFLOW_SETUP.md para configuración exacta'
    Write-Host '   - Copiar FLOW_ID de la URL'
    Write-Host ''
    Write-Host '3. PROBAR FUNCIONAMIENTO:'
    Write-Host '   .\scripts\04-test-mentor.ps1 <FLOW_ID>'
    Write-Host ''
    Write-Host '4. ENDPOINT PARA ERP:'
    Write-Host '   POST http://localhost:12347/api/v1/prediction/<FLOW_ID>'
    Write-Host ''
    Write-Host '=========================================='
    Write-Host ''
    Write-WarningMessage 'La configuración del chatflow en Flowise requiere interacción manual.'
    Write-WarningMessage 'Consultar MANUAL_EJECUCION.md para instrucciones detalladas.'

    Write-Log "Script completado en $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
    Write-Log 'Manteniendo servicios en ejecución...'
    Write-Log 'Presiona Ctrl+C para detener'

    while ($true) {
        Start-Sleep -Seconds 60
        if (-not (Test-ServiceRunning -ServiceName 'ollama') -or -not (Test-ServiceRunning -ServiceName 'chromadb') -or -not (Test-ServiceRunning -ServiceName 'flowise')) {
            Write-ErrorMessage 'Servicios se detuvieron inesperadamente'
            Invoke-DockerCompose logs | Out-Host
            throw 'El stack dejó de estar operativo.'
        }
    }
} catch {
    Write-ErrorMessage $_.Exception.Message
    exit 1
} finally {
    Pop-Location
}
