#Requires -Version 5.1

param(
    [string]$ChromaUrl = "http://localhost:12346",
    [string]$OllamaUrl = "http://localhost:12345"
)

Write-Host "Using CHROMA_URL: $ChromaUrl"
Write-Host "Using OLLAMA_HOST: $OllamaUrl"

$jsonFile = "data/mentor_seed_v1.json"
$collectionName = "mentor_cases_v1"

function CollectionExists {
    try {
        $response = Invoke-WebRequest -Uri "$ChromaUrl/api/v1/collections/$collectionName" -Method Head -ErrorAction Stop
        return $true
    } catch {
        return $false
    }
}

function CreateCollection {
    Write-Host "Creating collection: $collectionName"
    $payload = @{
        name = $collectionName
    } | ConvertTo-Json
    try {
        $response = Invoke-WebRequest -Uri "$ChromaUrl/api/v1/collections" -Method Post -Body $payload -ContentType "application/json" -ErrorAction Stop
        Write-Host "Collection created successfully"
    } catch {
        Write-Error "Error creating collection: $($_.Exception.Message)"
        exit 1
    }
}

# Check and create collection if needed
if (-not (CollectionExists)) {
    CreateCollection
} else {
    Write-Host "Collection $collectionName already exists"
}

# Read JSON and process each case
Write-Host "Reading $jsonFile and upserting documents..."

$cases = Get-Content $jsonFile | ConvertFrom-Json

foreach ($case in $cases) {
    $caseId = $case.case_id
    $body = $case.body
    $metadata = $case | Select-Object -Property * -ExcludeProperty case_id, body

    Write-Host "Processing case: $caseId"

    # Generate embedding
    $embedPayload = @{
        model = "nomic-embed-text"
        prompt = $body
    } | ConvertTo-Json

    try {
        $embedResponse = Invoke-WebRequest -Uri "$OllamaUrl/api/embed" -Method Post -Body $embedPayload -ContentType "application/json" -ErrorAction Stop
        $embedData = $embedResponse.Content | ConvertFrom-Json
        $embedding = $embedData.embedding
    } catch {
        Write-Error "Error generating embedding for $caseId"
        exit 1
    }

    # Prepare payload for single upsert
    $payload = @{
        ids = @($caseId)
        embeddings = @($embedding)
        metadatas = @($metadata)
        documents = @($body)
    } | ConvertTo-Json -Depth 10

    # Upsert single document to ChromaDB
    try {
        $upsertResponse = Invoke-WebRequest -Uri "$ChromaUrl/api/v1/collections/$collectionName/add" -Method Post -Body $payload -ContentType "application/json" -ErrorAction Stop
    } catch {
        Write-Error "Error upserting document $caseId : $($_.Exception.Message)"
        exit 1
    }

    Write-Host "Upserted $caseId successfully"
}

# Verify count
Write-Host "Verifying final count..."
try {
    $countResponse = Invoke-WebRequest -Uri "$ChromaUrl/api/v1/collections/$collectionName/count" -ErrorAction Stop
    $count = $countResponse.Content | ConvertFrom-Json
} catch {
    Write-Error "Error getting count: $($_.Exception.Message)"
    exit 1
}

if ($count -eq 20) {
    Write-Host "Success: Collection has $count documents"
} else {
    Write-Error "Error: Expected 20 documents, found $count"
    exit 1
}

Write-Host "Script completed successfully"