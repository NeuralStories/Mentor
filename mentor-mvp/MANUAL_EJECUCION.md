# Manual de Ejecución - MENTOR MVP

**Fecha:** 2026-04-15  
**Versión:** 1.0  
**Proyecto:** MENTOR MVP - Asistente preventivo para Decoraciones Egea

## Índice

1. [Requisitos Previos](#requisitos-previos)
2. [Instalación y Setup](#instalación-y-setup)
3. [Configuración del Chatflow](#configuración-del-chatflow)
4. [Pruebas y Validación](#pruebas-y-validación)
5. [Uso en Producción](#uso-en-producción)
6. [Troubleshooting](#troubleshooting)
7. [Referencias](#referencias)

---

## Requisitos Previos

### Hardware
- **CPU**: 4+ cores (recomendado 8+ cores)
- **RAM**: 16GB mínimo (32GB recomendado para qwen2.5:14b)
- **GPU**: NVIDIA con CUDA (opcional, acelera modelos grandes)
- **Disco**: 50GB espacio libre (modelos ocupan ~20GB)

### Software
- **Docker**: Versión 24+ con Docker Compose
- **Git**: Para clonar repositorio (opcional)
- **Navegador web**: Chrome/Firefox actualizado

### Conocimientos
- Conocimientos básicos de Docker y línea de comandos
- Acceso a terminal/powershell

### Puertos Requeridos
Asegurar que estos puertos estén libres:
- `12345` (Ollama)
- `12346` (ChromaDB)
- `12347` (Flowise)

---

## Instalación y Setup

### Paso 1: Navegar al Directorio del Proyecto

```bash
cd C:\Users\Usuari\Documents\CLI\Mento-EGEAi\mentor-mvp
```

### Paso 2: Verificar Archivos

Ejecutar verificación de archivos:

```bash
ls -la
```

Archivos requeridos:
- ✅ `docker-compose.yml`
- ✅ `.env`
- ✅ `data/mentor_seed_v1.json`
- ✅ `scripts/05-full-setup.sh` (y otros scripts)

### Paso 3: Ejecutar Setup Completo

```bash
./scripts/05-full-setup.sh
```

Este script ejecutará automáticamente:
1. `docker compose up -d` (inicia servicios)
2. Espera healthchecks de servicios
3. Auto-pull de modelos en Ollama
4. Población de ChromaDB con datos seed
5. Verificaciones finales

**Tiempo estimado:** 15-30 minutos (depende de velocidad de descarga de modelos)

### Paso 4: Verificar Servicios

```bash
docker compose ps
```

Debe mostrar:
```
NAME               STATUS         PORTS
mentor-chromadb    Up (healthy)   0.0.0.0:12346->8000/tcp
mentor-flowise     Up (healthy)   0.0.0.0:12347->3000/tcp
mentor-ollama      Up (healthy)   0.0.0.0:12345->11434/tcp
```

### Paso 5: Verificar Modelos

```bash
./scripts/02-verify-models.sh
```

Debe confirmar presencia de:
- qwen2.5:14b
- phi4
- nomic-embed-text

### Paso 6: Verificar Datos

```bash
./scripts/01-verify-infra.sh
```

Debe confirmar conectividad con ChromaDB.

---

## Configuración del Chatflow

### Paso 1: Acceder a Flowise UI

1. Abrir navegador: `http://localhost:12347`
2. Login con credenciales:
   - **Username:** `mentor_admin`
   - **Password:** `M3nt0r_Pr0d_2026!Secure`

### Paso 2: Crear Chatflow MENTOR

1. Hacer clic en **"Add New Chatflow"**
2. Nombre: `MENTOR`
3. Descripción: `Asistente preventivo para trabajadores de Decoraciones Egea`

### Paso 3: Configurar Nodos

#### Nodo 1: ChatOllama
```
Model: qwen2.5:14b
Base URL: http://ollama:11434
Temperature: 0.2
Top P: 0.9
Max Tokens: 2048
```

#### Nodo 2: Ollama Embeddings
```
Model: nomic-embed-text
Base URL: http://ollama:11434
```

#### Nodo 3: Chroma
```
URL: http://chromadb:8000
Collection: mentor_cases_v1
Top K: 5
```

#### Nodo 4: Buffer Memory
```
Memory Key: chat_history
Session ID: (dejar vacío)
```

#### Nodo 5: Conversational Retrieval QA Chain
- Conectar ChatOllama → Chat Model
- Conectar Ollama Embeddings → (automático)
- Conectar Chroma → Retriever
- Conectar Buffer Memory → Memory
- Añadir System Message (ver abajo)

### Paso 4: System Prompt

Pegar este prompt exacto en "System Message":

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

### Paso 5: Guardar Chatflow

1. Hacer clic en **"Save Chatflow"**
2. Copiar el **FLOW_ID** de la URL: `http://localhost:12347/canvas/<FLOW_ID>`

---

## Pruebas y Validación

### Prueba Manual en Flowise

1. En la UI de Flowise, hacer clic en el chat del chatflow
2. Probar preguntas como:
   - "¿Qué debo revisar antes de instalar parquet laminado sobre suelo radiante?"
   - "¿Cómo evitar errores al instalar puertas de interior?"
   - "¿Qué checklist seguir para muebles de cocina?"

3. Verificar respuestas incluyen:
   - ✅ Riesgos detectados
   - ✅ Casos históricos
   - ✅ Checklist accionable
   - ✅ Respuesta en español sin emojis

### Pruebas Automatizadas

```bash
./scripts/04-test-mentor.sh <FLOW_ID>
```

Este script ejecuta 5 preguntas y mide latencia (target: <30s).

### Verificación de Criterios de Éxito

| Criterio | Comando de Verificación | Resultado Esperado |
|----------|-------------------------|-------------------|
| Servicios UP | `docker compose ps` | 3 servicios healthy |
| Modelos cargados | `./scripts/02-verify-models.sh` | Todos los modelos presentes |
| Datos poblados | `./scripts/01-verify-infra.sh` | ChromaDB responde |
| API funcional | `./scripts/04-test-mentor.sh <ID>` | Latencia <30s, respuestas válidas |
| No alucinación | Test manual | "No tengo datos" cuando corresponde |

---

## Uso en Producción

### Endpoint ERP

El endpoint para integración ERP es:

```
POST http://localhost:12347/api/v1/prediction/<FLOW_ID>
```

Payload de ejemplo:
```json
{
  "question": "¿Qué debo revisar antes de instalar parquet laminado?",
  "streaming": false,
  "overrideConfig": {},
  "history": [],
  "uploads": [],
  "form": {}
}
```

### Monitoreo

```bash
# Ver logs de servicios
docker compose logs -f ollama
docker compose logs -f chromadb
docker compose logs -f flowise

# Verificar healthchecks
docker compose ps
```

### Backup de Datos

```bash
# Backup de volúmenes Docker
docker run --rm -v mentor-mvp_ollama_data:/source -v ./data/backups:/backup alpine tar czf /backup/ollama_backup_$(date +%Y%m%d).tar.gz -C /source .
```

---

## Troubleshooting

### Problema: Servicios no inician

**Síntoma:** `docker compose ps` muestra servicios stopped

**Solución:**
```bash
docker compose logs <servicio>
docker compose restart
```

### Problema: Modelos no descargan

**Síntoma:** `02-verify-models.sh` falla

**Solución:**
- Verificar conexión a internet
- Si no hay GPU: editar `.env` cambiar `OLLAMA_CHAT_MODEL=qwen2.5:7b`
- Reiniciar Ollama: `docker compose restart ollama`

### Problema: ChromaDB no responde

**Síntoma:** `01-verify-infra.sh` falla en ChromaDB

**Solución:**
```bash
docker compose logs chromadb
# Si imagen slim no tiene curl, verificar con:
curl -f http://localhost:12346/api/v2/heartbeat
```

### Problema: Flowise no carga chatflow

**Síntoma:** Error al guardar chatflow

**Solución:**
- Verificar conectividad interna: desde Flowise container probar `curl http://ollama:11434/api/tags`
- Reiniciar Flowise: `docker compose restart flowise`

### Problema: Respuestas lentas (>30s)

**Solución:**
- Verificar GPU disponible
- Reducir Top K en Chroma de 5 a 3
- Usar modelo más pequeño: `qwen2.5:7b`

### Problema: Alucinaciones en respuestas

**Solución:**
- Verificar que casos históricos existen en colección
- Ajustar system prompt (más estricto)
- Reducir temperature en ChatOllama

### Problema: Puerto ocupado

**Solución:**
```bash
# Encontrar proceso usando puerto
netstat -ano | findstr :12347
# Matar proceso o cambiar puerto en docker-compose.yml
```

---

## Referencias

- **TASKS.md**: Lista de tareas completadas
- **IMPLEMENTATION_PLAN.md**: Especificaciones técnicas detalladas
- **STATUS.md**: Estado actual del proyecto
- **CHATFLOW_SETUP.md**: Guía detallada de configuración Flowise
- **data/mentor_seed_v1.json**: Datos históricos de casos

### Contacto

Para soporte técnico:
- Verificar logs: `docker compose logs`
- Documentar error con timestamp y comandos ejecutados
- Revisar IMPLEMENTATION_PLAN.md para decisiones técnicas

---

**Fin del Manual de Ejecución**

Para comenzar: ejecutar `./scripts/05-full-setup.sh` y seguir los pasos en orden.</content>
<parameter name="filePath">C:\Users\Usuari\Documents\CLI\Mento-EGEAi\mentor-mvp\MANUAL_EJECUCION.md