# MENTOR MVP — Plan Maestro de Implementación

Actualizado: 2026-04-14

## Diagnóstico del Estado Actual

| Componente | Estado | Problema |
|---|---|---|
| **Estructura dirs** | ✅ Existe | — |
| **docker-compose.yml** | ⚠️ Parcial | Solo Ollama + Flowise. ChromaDB eliminado por inestabilidad |
| **Ollama** | ✅ Operativo | Puerto 12345, pero **sin modelos descargados** |
| **Flowise** | ⚠️ Operativo | Imagen `:latest` sin pin de versión. Config JSON vacía `{}` |
| **ChromaDB** | ❌ Roto | `init.sh` usa `dumb-init -- chroma-server` (no existe en imagen oficial). Intenta instalar `curl` innecesariamente. Puerto config (12346) no corresponde al interno (8000) |
| **Datos seed** | ❌ No existe | `data/` vacío — sin `mentor_seed_v1.json` |
| **Chatflow** | ❌ No existe | No hay chatflow configurado en Flowise |
| **Scripts** | ⚠️ Parcial | `01-verify-infra.sh` y `02-verify-models.sh` existen pero incompletos |

---

## Decisiones de Diseño Clave

> **[IMPORTANTE] ChromaDB — causa raíz del bloqueo anterior**
> El `init.sh` custom usaba `dumb-init -- chroma-server` (binario inexistente en la imagen oficial).
> La imagen `ghcr.io/chroma-core/chroma` tiene su propio entrypoint.
> **Solución: no sobreescribir el entrypoint. Usar la imagen oficial tal cual.**
> El healthcheck debe usar `/dev/tcp` (la imagen slim no tiene `curl`).

> **[SEGURIDAD] Flowise CVE-2025-59528 (CVSS 10.0, RCE)**
> Afecta versiones < 3.0.6. La imagen `:latest` sin pin es un riesgo.
> **Fijar a `flowiseai/flowise:3.1.1` mínimo. Mantener `FLOWISE_DISABLE_CUSTOM_MCP=true`.**

---

## Arquitectura Docker Final

```
┌─────────────────────────────────────────────────┐
│                mentor-network (bridge)           │
│                172.20.0.0/24                     │
│                                                  │
│  ┌──────────┐  ┌──────────┐  ┌──────────────┐   │
│  │  Ollama   │  │ ChromaDB │  │   Flowise    │   │
│  │ :11434    │  │  :8000   │  │   :3000      │   │
│  │ (→12345)  │  │ (→12346) │  │   (→12347)   │   │
│  └──────────┘  └──────────┘  └──────────────┘   │
│                                                  │
│  Flowise → http://ollama:11434  (ChatOllama)     │
│  Flowise → http://chromadb:8000 (Chroma Store)   │
└─────────────────────────────────────────────────┘

Host accede:
  Ollama:   http://localhost:12345
  Chroma:   http://localhost:12346
  Flowise:  http://localhost:12347
```

---

## Cambios Propuestos por Componente

### Componente 1: Docker Infrastructure

#### [MODIFY] docker-compose.yml

Reescritura completa con 3 servicios estables:

- **Ollama**: sin cambios sustanciales, mantener puerto `12345:11434`
- **ChromaDB**: imagen `ghcr.io/chroma-core/chroma:latest`, puerto `12346:8000`,
  healthcheck con `/dev/tcp`, sin entrypoint custom, persistencia en `./chroma/data`
- **Flowise**: fijar imagen a `flowiseai/flowise:3.1.1`, `depends_on` con healthcheck
  de Ollama y ChromaDB, entrypoint con sleep para dar tiempo a dependencias

#### [MODIFY] .env

- Descomentar y ajustar variables de ChromaDB
- Añadir `CHROMA_COLLECTION=mentor_cases_v1`
- Añadir variables de modelos: `OLLAMA_CHAT_MODEL`, `OLLAMA_EMBED_MODEL`

---

### Componente 2: ChromaDB (arreglo definitivo)

#### [DELETE] chroma/config/chroma-config.json

- Eliminar — la imagen oficial se configura por env vars, no por archivo config custom

#### [DELETE] chroma/scripts/init.sh

- Eliminar — era la causa del fallo. La imagen oficial tiene su propio entrypoint

---

### Componente 3: Ollama (auto-pull de modelos)

#### [MODIFY] ollama/scripts/init.sh

Reescribir para:
1. Arrancar `ollama serve` en background
2. Esperar a que esté listo (poll a `/api/tags`)
3. Pull automático de `qwen2.5:14b`, `phi4`, `nomic-embed-text`
4. Mantener el proceso `serve` en foreground (wait)

---

### Componente 4: Datos Seed

#### [NEW] data/mentor_seed_v1.json

20 casos de incidencias con la plantilla definida:

```json
{
  "case_id": "INC-2026-0001",
  "fecha": "2026-03-04",
  "tipo_trabajo": "parquet",
  "subtipo": "laminado_sobre_radiante",
  "fase": "instalacion",
  "cliente_ref": "CLI-01234",
  "ubicacion_ref": "MAD-Mallorca-2024",
  "material_ref": "MAT-LAM-AC5-12MM",
  "proveedor_ref": "PROV-ACME",
  "gravedad": "alta",
  "coste_estimado_eur": 860,
  "tiempo_perdido_h": 6,
  "palabras_clave": "junta dilatacion|suelo radiante|levantamiento|humedad",
  "body": "CONTEXTO: ...\nTAREA: ...\nERROR/SINTOMA: ...\nCAUSA RAIZ: ...\nSOLUCION APLICADA: ...\nPREVENCION FUTURA: ...\nCHECKLIST OPERARIO: ..."
}
```

**Distribución de los 20 casos:**

| Tipo trabajo | Cantidad | Categoría |
|---|---|---|
| Parquet/Suelos | 6 | 3 fallos caros + 2 éxitos + 1 proveedor |
| Puertas | 4 | 2 fallos caros + 1 éxito + 1 proveedor |
| Muebles/Carpintería | 4 | 2 fallos caros + 1 éxito + 1 material |
| Tapicería | 3 | 2 fallos caros + 1 éxito |
| Reformas/Obra | 3 | 1 fallo caro + 1 éxito + 1 proveedor |

**Reglas de la plantilla (no negociables):**
- `palabras_clave`: string con `|` como separador (NO array — Chroma no acepta arrays en metadata)
- `body`: mismo orden de secciones siempre (CONTEXTO/TAREA/ERROR/CAUSA/SOLUCIÓN/PREVENCIÓN/CHECKLIST)
- Todos los valores de metadata: primitivos (string, number, bool) — sin objetos ni listas anidadas

---

### Componente 5: Scripts de Automatización

#### [MODIFY] scripts/01-verify-infra.sh
- Añadir verificación de ChromaDB en `localhost:12346`
- Endpoint: `/api/v2/heartbeat`

#### [MODIFY] scripts/02-verify-models.sh
- Verificar presencia específica de `qwen2.5:14b`, `phi4`, `nomic-embed-text`
- Test rápido de `/api/embed` con texto de prueba

#### [NEW] scripts/03-seed-chroma.sh
Script que:
1. Lee `data/mentor_seed_v1.json`
2. Crea colección `mentor_cases_v1` si no existe
3. Genera embeddings con Ollama `/api/embed` (nomic-embed-text)
4. Upsert en ChromaDB vía API REST
5. Verifica conteo final

#### [NEW] scripts/04-test-mentor.sh
Script con 5 preguntas de test automatizadas contra la Flowise Prediction API

#### [NEW] scripts/05-full-setup.sh
Script maestro que ejecuta todo en orden:
1. `docker compose up -d`
2. Espera healthchecks
3. Espera auto-pull de modelos (Ollama init.sh)
4. Ejecuta seed (03-seed-chroma.sh)
5. Ejecuta verificación (01-verify-infra.sh + 02-verify-models.sh)

---

### Componente 6: Chatflow MENTOR (Flowise UI)

Se configura vía UI de Flowise. Receta exacta:

**Nodos del chatflow:**

| Nodo | Config |
|---|---|
| **ChatOllama** | Model: `qwen2.5:14b`, Base URL: `http://ollama:11434`, Temperature: `0.2` |
| **Ollama Embeddings** | Model: `nomic-embed-text`, Base URL: `http://ollama:11434` |
| **Chroma** | URL: `http://chromadb:8000`, Collection: `mentor_cases_v1`, Top K: `5` |
| **Buffer Memory** | Memory Key: `chat_history`, Session ID: dinámico |
| **Conversational Retrieval QA Chain** | Chat Model + Retriever + Memory + Prompt |

**System Prompt MENTOR:**

```
Rol: MENTOR (soporte operativo). Eres un asistente preventivo para trabajadores de Decoraciones Egea.

Reglas duras:
- No inventes datos. Si el contexto recuperado no contiene evidencia, dilo explícitamente.
- Prioriza prevención: errores previos, causística, checklist antes de ejecutar.
- Responde en español (España). Sin emojis.

Salida obligatoria (siempre):
1. Riesgos detectados (máximo 5, en orden de gravedad)
2. Casos históricos similares (máximo 3): case_id + qué pasó + cómo evitarlo
3. Checklist antes de empezar (máximo 8 ítems, accionables)
4. Si falta información: qué dato exacto necesitas para afinar
```

**Payload ERP (Flowise Prediction API):**

```json
{
  "question": "Voy a instalar parquet laminado sobre suelo radiante. Qué debo revisar antes de empezar?",
  "streaming": false,
  "overrideConfig": {},
  "history": [],
  "uploads": [],
  "form": {}
}
```

Endpoint: `POST http://<FLOWISE_HOST>:12347/api/v1/prediction/<FLOW_ID>`

---

## Plan de Ejecución — 14 Días

| Día | Entregable | Tareas |
|---|---|---|
| **1** | Docker stack 3 servicios UP | Reescribir `docker-compose.yml`. Eliminar init.sh de Chroma. Actualizar `.env`. `docker compose up -d` |
| **2** | Modelos descargados | Reescribir `ollama/scripts/init.sh` con auto-pull. Verificar con `02-verify-models.sh`. Test `/api/chat` y `/api/embed` |
| **3** | Infra verificada E2E | Actualizar `01-verify-infra.sh` con Chroma. Verificar red interna. Crear `05-full-setup.sh` |
| **4–5** | `mentor_seed_v1.json` completo | 20 casos con plantilla JSON (10 fallos + 5 éxitos + 5 proveedor/material) |
| **6** | ChromaDB poblado | Crear `03-seed-chroma.sh`. Upsert 20 documentos. Verificar conteo |
| **7–8** | Chatflow MENTOR funcional | Montar chatflow en Flowise UI. Configurar prompt. Test manual 5 preguntas |
| **9** | API integrada con ERP | Obtener `FLOW_ID`. Crear `04-test-mentor.sh`. Probar `POST /api/v1/prediction/:id` |
| **10–11** | Test con operarios | 10-20 preguntas reales. Medir: utilidad, precisión, latencia, alucinaciones |
| **12** | Ajustes datos + prompt | Iterar seed. Refinar prompt. Ajustar Top K |
| **13** | Hardening | Verificar Flowise ≥ 3.0.6. Revisar env vars seguridad. Backup volúmenes |
| **14** | Go/No-Go | Validar criterios. Documentar en STATUS.md. Definir siguiente incremento |

---

## Criterios de Éxito (Go/No-Go día 14)

| Criterio | Métrica |
|---|---|
| Recomendaciones accionables | Checklist + casos históricos en ≥ 3 de los 5 tipos de trabajo |
| No alucinación | "no tengo datos suficientes" en ≥ 90% de casos sin evidencia |
| API consumible | `POST /api/v1/prediction/:id` responde en < 30s |
| Estabilidad | Stack Docker aguanta 24h sin restart manual |

---

## Plan de Verificación

### Tests Automatizados
- `scripts/01-verify-infra.sh` — 3 servicios UP + healthchecks
- `scripts/02-verify-models.sh` — 3 modelos presentes + test embed
- `scripts/03-seed-chroma.sh` — 20 documentos en `mentor_cases_v1`
- `scripts/04-test-mentor.sh` — 5 preguntas tipo contra Prediction API
- `scripts/05-full-setup.sh` — setup completo E2E desde cero

### Verificación Manual
- Chatflow funcional en UI Flowise (`http://localhost:12347`)
- Respuestas MENTOR con datos del historial (no genéricos)
- Latencia aceptable desde ERP

---

## Qué queda fuera del MVP (no tocar en 14 días)

- CrewAI / multi-agente / orquestación compleja
- LangGraph (entra cuando necesites loops + checkpoints + persistencia de estado)
- RAGFlow (entra para ingestión masiva industrial)
- n8n (entra para automatización de logs/ingesta en siguiente incremento)
