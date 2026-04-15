# MENTOR MVP — Tasks

Actualizado: 2026-04-14

## Día 1: Docker Stack Completo (3 servicios)

- [ ] Reescribir `docker-compose.yml` con 3 servicios: Ollama, ChromaDB, Flowise
  - [ ] Ollama: `ollama/ollama:latest`, puerto `12345:11434`, volumen persistente
  - [ ] ChromaDB: `ghcr.io/chroma-core/chroma:latest`, puerto `12346:8000`, healthcheck `/dev/tcp`
  - [ ] Flowise: `flowiseai/flowise:3.1.1`, puerto `12347:3000`, `depends_on` con healthchecks
- [ ] Eliminar `chroma/scripts/init.sh` (causa del fallo anterior)
- [ ] Eliminar `chroma/config/chroma-config.json` (no necesario con imagen oficial)
- [ ] Actualizar `.env` con variables de ChromaDB descomentadas + variables de modelos
- [ ] `docker compose up -d` y verificar 3 servicios UP
- [ ] Verificar healthchecks con `docker compose ps`

## Día 2: Modelos Cargados y Verificados

- [ ] Reescribir `ollama/scripts/init.sh` con auto-pull de modelos
  - [ ] `qwen2.5:14b` (o `qwen2.5:7b` si no hay GPU)
  - [ ] `phi4`
  - [ ] `nomic-embed-text`
- [ ] Verificar modelos con `02-verify-models.sh`
- [ ] Test manual cURL: `POST /api/chat` con qwen2.5
- [ ] Test manual cURL: `POST /api/embed` con nomic-embed-text

## Día 3: Verificación E2E de Infraestructura

- [ ] Actualizar `scripts/01-verify-infra.sh` para incluir ChromaDB
- [ ] Verificar conectividad interna Docker:
  - [ ] Flowise → `http://ollama:11434/` (desde dentro del contenedor)
  - [ ] Flowise → `http://chromadb:8000/api/v2/heartbeat` (desde dentro del contenedor)
- [ ] Crear `scripts/05-full-setup.sh` (orquesta todo)
- [ ] Documentar troubleshooting en STATUS.md

## Días 4–5: Datos Seed (20 casos)

- [ ] Crear `data/mentor_seed_v1.json` con 20 objetos
  - [ ] 6 casos Parquet/Suelos (3 fallos + 2 éxitos + 1 proveedor)
  - [ ] 4 casos Puertas (2 fallos + 1 éxito + 1 proveedor)
  - [ ] 4 casos Muebles/Carpintería (2 fallos + 1 éxito + 1 material)
  - [ ] 3 casos Tapicería (2 fallos + 1 éxito)
  - [ ] 3 casos Reformas/Obra (1 fallo + 1 éxito + 1 proveedor)
- [ ] Validar metadata primitiva (no arrays, no objetos anidados)
- [ ] Validar `body` con estructura consistente: CONTEXTO/TAREA/ERROR/CAUSA/SOLUCIÓN/PREVENCIÓN/CHECKLIST

## Día 6: ChromaDB Poblado

- [ ] Crear `scripts/03-seed-chroma.sh`
  - [ ] Leer `data/mentor_seed_v1.json`
  - [ ] Crear colección `mentor_cases_v1` en ChromaDB
  - [ ] Generar embeddings con Ollama `/api/embed` (nomic-embed-text)
  - [ ] Upsert 20 documentos con metadata
  - [ ] Verificar conteo: `GET /api/v1/collections/mentor_cases_v1`
- [ ] Test de retrieval: query de prueba → documentos relevantes

## Días 7–8: Chatflow MENTOR en Flowise

- [ ] Acceder a Flowise UI (`http://localhost:12347`)
- [ ] Crear nuevo Chatflow "MENTOR"
- [ ] Añadir y configurar nodos:
  - [ ] **ChatOllama**: model=`qwen2.5:14b`, baseURL=`http://ollama:11434`, temperature=`0.2`
  - [ ] **Ollama Embeddings**: model=`nomic-embed-text`, baseURL=`http://ollama:11434`
  - [ ] **Chroma**: URL=`http://chromadb:8000`, collection=`mentor_cases_v1`, topK=`5`
  - [ ] **Buffer Memory**: memoryKey=`chat_history`
  - [ ] **Conversational Retrieval QA Chain**: conectar todos los nodos + system prompt
- [ ] Configurar System Prompt MENTOR
- [ ] Test manual: 5 preguntas en el chat de Flowise
- [ ] Guardar chatflow y anotar `FLOW_ID`

## Día 9: API Integrada con ERP

- [ ] Crear `scripts/04-test-mentor.sh` con 5 preguntas automatizadas
- [ ] Probar payload real contra `POST /api/v1/prediction/<FLOW_ID>`

  ```json
  {
    "question": "Voy a instalar parquet laminado sobre suelo radiante...",
    "streaming": false
  }
  ```

- [ ] Medir latencia (target: < 30s)
- [ ] Documentar endpoint y payload para equipo de ERP

## Días 10–11: Testing con Operarios

- [ ] Preparar 10-20 preguntas reales por tipo de trabajo
- [ ] Ejecutar preguntas contra MENTOR y registrar:
  - [ ] ¿Útil? (sí/no/parcial)
  - [ ] ¿Precisa? (datos correctos del historial)
  - [ ] ¿Alucinó? (inventó datos no existentes)
  - [ ] Latencia (segundos)
- [ ] Identificar patrones de fallo por tipo de pregunta

## Día 12: Ajustes de Datos y Prompt

- [ ] Iterar `mentor_seed_v1.json` según feedback
- [ ] Re-ejecutar seed si se modifican documentos
- [ ] Ajustar system prompt si hay alucinaciones o respuestas genéricas
- [ ] Ajustar Top K (subir si falta contexto, bajar si hay ruido)

## Día 13: Hardening y Seguridad

- [ ] Confirmar imagen Flowise ≥ 3.0.6 (CVE-2025-59528 parcheado)
- [ ] Verificar variables de seguridad activas en `.env`:
  - [ ] `FLOWISE_DISABLE_CUSTOM_MCP=true`
  - [ ] `FLOWISE_DISABLE_WEB_SCRAPING=true`
  - [ ] `HTTP_SECURITY_CHECK=true`
  - [ ] `PATH_TRAVERSAL_SAFETY=true`
- [ ] Confirmar Flowise NO expuesto a Internet
- [ ] Backup de volúmenes Docker: `ollama_data`, `flowise_data`, `chroma_data`
- [ ] Crear `scripts/06-backup.sh`

## Día 14: Go/No-Go

- [ ] Validar criterios de éxito:
  - [ ] ¿Recomendaciones accionables en ≥ 3 de 5 tipos de trabajo?
  - [ ] ¿MENTOR declara "no tengo datos" sin inventar?
  - [ ] ¿API responde en < 30s de forma estable?
  - [ ] ¿Stack aguanta 24h sin restart manual?
- [ ] Actualizar `STATUS.md` con resultado final
- [ ] Si **Go**: definir siguiente incremento (más datos, n8n para ingesta)
- [ ] Si **No-Go**: documentar gaps y plan de remediación
