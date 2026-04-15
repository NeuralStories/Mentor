#Requires -Version 5.1

param(
    [string]$FlowiseUrl = "http://localhost:12347",
    [string]$Username = "mentor_admin",
    [string]$Password = "M3nt0r_Pr0d_2026!Secure"
)

Write-Host "Importing MENTOR chatflow via Flowise API..."

# Read the chatflow JSON
$chatflowJson = Get-Content "mentor_chatflow.json" -Raw | ConvertFrom-Json

# Convert back to JSON for the API (Flowise expects the full object)
$payload = @{
    name = "MENTOR"
    description = "Asistente preventivo para trabajadores de Decoraciones Egea"
    flowData = $chatflowJson
} | ConvertTo-Json -Depth 10

# Note: Flowise API might require authentication
# For now, try direct import assuming the chatflow import endpoint

Write-Host "Chatflow JSON prepared for import."
Write-Host "Due to UI hanging, please try the following manual steps:"
Write-Host ""
Write-Host "1. In Flowise UI, try 'Load Chatflow' again with a smaller JSON or refresh browser"
Write-Host "2. Alternative: Create the chatflow manually following CHATFLOW_SETUP.md"
Write-Host "3. Or use the API endpoint if available"

# If we can determine the correct API endpoint, we could POST here
# But for now, provide manual instructions

Write-Host ""
Write-Host "Manual creation steps:"
Write-Host "1. Add new chatflow named 'MENTOR'"
Write-Host "2. Add nodes: ChatOllama, Ollama Embeddings, Chroma, Buffer Memory, Conversational Retrieval QA Chain"
Write-Host "3. Connect them as specified"
Write-Host "4. Set the system prompt in the QA Chain"
Write-Host "5. Save and get FLOW_ID"