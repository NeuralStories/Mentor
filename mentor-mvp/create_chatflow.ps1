#Requires -Version 5.1

param(
    [string]$FlowiseUrl = "http://localhost:12347"
)

Write-Host "Attempting to create MENTOR chatflow via Flowise API..."

# This is a basic structure - Flowise API might require authentication
# For now, provide manual step-by-step instructions

Write-Host ""
Write-Host "Since UI import is hanging, let's create the chatflow manually step by step:"
Write-Host ""

Write-Host "1. In Flowise, click 'Add New Chatflow'"
Write-Host "   - Name: MENTOR"
Write-Host "   - Description: Asistente preventivo para trabajadores de Decoraciones Egea"
Write-Host ""

Write-Host "2. Add these nodes one by one:"
Write-Host "   a) ChatOllama:"
Write-Host "      - Model: qwen2.5:14b"
Write-Host "      - Base URL: http://ollama:11434"
Write-Host "      - Temperature: 0.2"
Write-Host "      - Top P: 0.9"
Write-Host "      - Max Tokens: 2048"
Write-Host ""

Write-Host "   b) Ollama Embeddings:"
Write-Host "      - Model: nomic-embed-text"
Write-Host "      - Base URL: http://ollama:11434"
Write-Host ""

Write-Host "   c) Chroma:"
Write-Host "      - URL: http://chromadb:8000"
Write-Host "      - Collection: mentor_cases_v1"
Write-Host "      - Top K: 5"
Write-Host ""

Write-Host "   d) Buffer Memory:"
Write-Host "      - Memory Key: chat_history"
Write-Host "      - Session ID: (leave empty)"
Write-Host ""

Write-Host "   e) Conversational Retrieval QA Chain:"
Write-Host "      - System Message Prompt: (paste the MENTOR prompt)"
Write-Host ""

Write-Host "3. Connect the nodes:"
Write-Host "   - ChatOllama → Chat Model (in QA Chain)"
Write-Host "   - Chroma → Retriever (in QA Chain)"
Write-Host "   - Buffer Memory → Memory (in QA Chain)"
Write-Host ""

Write-Host "4. Save the chatflow and copy the FLOW_ID from the URL"
Write-Host ""

Write-Host "Take it slow, add one node at a time, and save frequently."