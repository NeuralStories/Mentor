#Requires -Version 5.1

param(
    [string]$FlowiseUrl = "http://localhost:12347",
    [string]$ApiKey = ""
)

Write-Host "Creating MENTOR chatflow automatically via Flowise API..."

# First, try to create without auth (for local development)
$chatflowData = @{
    name = "MENTOR"
    description = "Asistente preventivo para trabajadores de Decoraciones Egea"
    flowData = @{
        nodes = @(
            @{
                id = "chatOllama_1"
                position = @{ x = 100; y = 100 }
                type = "customNode"
                data = @{
                    id = "chatOllama_1"
                    label = "ChatOllama"
                    name = "chatOllama"
                    type = "ChatOllama"
                    category = "Chat Models"
                    inputParams = @(
                        @{ name = "modelName"; value = "qwen2.5:14b" }
                        @{ name = "baseUrl"; value = "http://ollama:11434" }
                        @{ name = "temperature"; value = 0.2 }
                        @{ name = "topP"; value = 0.9 }
                        @{ name = "maxTokens"; value = 2048 }
                    )
                    outputAnchors = @(
                        @{
                            name = "output"
                            label = "ChatOllama"
                            type = "ChatOllama | BaseChatModel | BaseLanguageModel | BaseLangChain | Serializable"
                        }
                    )
                }
            }
            @{
                id = "chroma_1"
                position = @{ x = 100; y = 300 }
                type = "customNode"
                data = @{
                    id = "chroma_1"
                    label = "Chroma"
                    name = "chroma"
                    type = "Chroma"
                    category = "Vector Stores"
                    inputParams = @(
                        @{ name = "chromaURL"; value = "http://chromadb:8000" }
                        @{ name = "collectionName"; value = "mentor_cases_v1" }
                        @{ name = "topK"; value = 5 }
                    )
                    outputAnchors = @(
                        @{
                            name = "output"
                            label = "Chroma"
                            type = "Chroma | VectorStore | BaseRetriever | BaseLangChain | Serializable"
                        }
                    )
                }
            }
            @{
                id = "bufferMemory_1"
                position = @{ x = 100; y = 500 }
                type = "customNode"
                data = @{
                    id = "bufferMemory_1"
                    label = "Buffer Memory"
                    name = "bufferMemory"
                    type = "BufferMemory"
                    category = "Memory"
                    inputParams = @(
                        @{ name = "memoryKey"; value = "chat_history" }
                        @{ name = "sessionId"; value = "" }
                    )
                    outputAnchors = @(
                        @{
                            name = "output"
                            label = "BufferMemory"
                            type = "BufferMemory | BaseMemory | BaseLangChain | Serializable"
                        }
                    )
                }
            }
            @{
                id = "conversationalRetrievalQAChain_1"
                position = @{ x = 400; y = 300 }
                type = "customNode"
                data = @{
                    id = "conversationalRetrievalQAChain_1"
                    label = "Conversational Retrieval QA Chain"
                    name = "conversationalRetrievalQAChain"
                    type = "ConversationalRetrievalQAChain"
                    category = "Chains"
                    inputParams = @(
                        @{
                            name = "systemMessagePrompt"
                            value = "Rol: MENTOR (soporte operativo). Eres un asistente preventivo para trabajadores de Decoraciones Egea.`n`nReglas duras:`n- No inventes datos. Si el contexto recuperado no contiene evidencia, dilo explícitamente.`n- Prioriza prevención: errores previos, causística, checklist antes de ejecutar.`n- Responde en español (España). Sin emojis.`n`nSalida obligatoria (siempre):`n1. Riesgos detectados (máximo 5, en orden de gravedad)`n2. Casos históricos similares (máximo 3): case_id + qué pasó + cómo evitarlo`n3. Checklist antes de empezar (máximo 8 ítems, accionables)`n4. Si falta información: qué dato exacto necesitas para afinar"
                        }
                    )
                    inputAnchors = @(
                        @{ name = "chatModel"; label = "Chat Model"; type = "BaseChatModel" }
                        @{ name = "retriever"; label = "Retriever"; type = "BaseRetriever" }
                        @{ name = "memory"; label = "Memory"; type = "BaseMemory" }
                    )
                    outputAnchors = @(
                        @{
                            name = "output"
                            label = "ConversationalRetrievalQAChain"
                            type = "ConversationalRetrievalQAChain | BaseChain | BaseLangChain | Serializable"
                        }
                    )
                }
            }
        )
        edges = @(
            @{
                source = "chatOllama_1"
                sourceHandle = "output"
                target = "conversationalRetrievalQAChain_1"
                targetHandle = "chatModel"
            }
            @{
                source = "chroma_1"
                sourceHandle = "output"
                target = "conversationalRetrievalQAChain_1"
                targetHandle = "retriever"
            }
            @{
                source = "bufferMemory_1"
                sourceHandle = "output"
                target = "conversationalRetrievalQAChain_1"
                targetHandle = "memory"
            }
        )
        viewport = @{ x = 0; y = 0; zoom = 1 }
    }
} | ConvertTo-Json -Depth 10

try {
    $headers = @{}
    if ($ApiKey) {
        # Try different header formats
        $headers["x-api-key"] = $ApiKey
        # $headers["Authorization"] = "Bearer $ApiKey"
        # $headers["apikey"] = $ApiKey
    }
    $response = Invoke-WebRequest -Uri "$FlowiseUrl/api/v1/chatflows" -Method Post -Body $chatflowData -ContentType "application/json" -Headers $headers -ErrorAction Stop
    $result = $response.Content | ConvertFrom-Json
    Write-Host "✅ Chatflow created successfully!"
    Write-Host "FLOW_ID: $($result.id)"
    Write-Host ""
    Write-Host "Test it with:"
    Write-Host ".\scripts\04-test-mentor.ps1 $($result.id)"
} catch {
    Write-Host "❌ Failed to create chatflow via API: $($_.Exception.Message)"
    Write-Host ""
    Write-Host "To fix this:"
    Write-Host "1. Go to Flowise Settings > API Keys"
    Write-Host "2. Generate a new API key"
    Write-Host "3. Run: .\auto_create_chatflow.ps1 -ApiKey 'your-api-key-here'"
}