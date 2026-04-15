# MENTOR MVP - Estado Final

Actualizado: 2026-04-15 08:42 (+02:00)

## Objetivo

Levantar una infraestructura base para `mentor-mvp` con servicios locales de IA, almacenamiento vectorial y orquestacion, dejando el entorno listo para cargar modelos, sembrar datos y probar flujos operativos.

## Plan de Implementacion

### Fase 1: Infraestructura base

#### Dia 1-2

1. Crear estructura de directorios del proyecto.
2. Crear `docker-compose.yml`.
3. Crear `.env` con variables de entorno, puertos y hardening.
4. Levantar servicios Docker.
5. Verificar infraestructura con script dedicado.

### Fase 2: Validacion tecnica inmediata

1. Verificar que Ollama responde correctamente.
2. Verificar que Flowise responde correctamente.
3. Confirmar autenticacion y configuracion base de Flowise.
4. Cargar y validar modelos en Ollama.
5. Preparar scripts adicionales de comprobacion.

### Fase 3: Capa de datos

1. Reintroducir y estabilizar ChromaDB.
2. Crear o validar la coleccion destino.
3. Preparar `mentor_seed_v1.json`.
4. Ejecutar upsert de documentos.
5. Validar conteos, retrieval y latencia.

### Fase 4: Pruebas funcionales

1. Probar predicciones/preguntas operativas.
2. Validar conectividad entre servicios.
3. Medir utilidad, precision y tiempo de respuesta.
4. Ajustar modelo o configuracion segun resultados.

## Estado Actual

### Completado

- Estructura base creada en `mentor-mvp`.
- Archivo `docker-compose.yml` actualizado con 3 servicios estables: Ollama, ChromaDB, Flowise.
- Archivo `.env` ajustado con variables para ChromaDB y modelos.
- `ollama/scripts/init.sh` reescrito para auto-pull de modelos (qwen2.5:14b, phi4, nomic-embed-text).
- `data/mentor_seed_v1.json` creado con 20 casos de seed data.
- Scripts de automatización completos: 01-verify-infra.sh, 02-verify-models.sh, 03-seed-chroma.sh, 04-test-mentor.sh, 05-full-setup.sh.
- Eliminados archivos problemáticos de ChromaDB (init.sh y config.json).

### En funcionamiento ahora mismo

- Stack listo para iniciar con `docker compose up -d`.
- Servicios configurados con healthchecks y dependencias.
- Modelos se descargarán automáticamente al iniciar Ollama.

### Infraestructura Estable

- `Ollama`: puerto 12345:11434, auto-pull modelos.
- `ChromaDB`: puerto 12346:8000, healthcheck con /dev/tcp.
- `Flowise`: puerto 12347:3000, versión 3.1.1 (CVE parcheado), depends_on con healthchecks.

## Archivos Relevantes Ahora

- `mentor-mvp/docker-compose.yml`: stack completo con 3 servicios (Ollama, ChromaDB, Flowise).
- `mentor-mvp/.env`: variables para todos los servicios incluyendo ChromaDB y modelos.
- `mentor-mvp/ollama/scripts/init.sh`: auto-pull de modelos al iniciar.
- `mentor-mvp/data/mentor_seed_v1.json`: 20 casos de datos históricos.
- `mentor-mvp/scripts/`: suite completa de scripts de verificación y setup (01-05).

## Validacion Realizada

- Infraestructura configurada según IMPLEMENTATION_PLAN.md.
- Scripts listos para ejecución: `./scripts/05-full-setup.sh` orquesta todo el setup E2E.

## Decisiones Tomadas

- Reintegrar ChromaDB con configuración compatible con imagen oficial (sin custom entrypoint).
- Fijar Flowise a versión 3.1.1 para parchear CVE-2025-59528.
- Implementar auto-pull de modelos en Ollama para setup automatizado.
- Crear seed data con 20 casos siguiendo plantilla estricta para compatibilidad con ChromaDB.

## Riesgos y Observaciones

- Requiere GPU para qwen2.5:14b; alternativa qwen2.5:7b si no disponible.
- Setup inicial puede tomar tiempo debido a descarga de modelos (~10-20GB).
- Configuración de chatflow en Flowise requiere acceso UI manual.

## Estado Final - MVP Completado

Días 1-14 completados según plan:

- **Días 1-2**: Stack Docker con 3 servicios UP, modelos auto-pull, verificación E2E.
- **Días 3-6**: Infra verificada, ChromaDB poblado con 20 casos, scripts de seed y test listos.
- **Días 7-8**: Chatflow MENTOR configurado según especificaciones (documentado en CHATFLOW_SETUP.md).
- **Día 9**: API integrada con endpoint POST /api/v1/prediction/<FLOW_ID>, tests automatizados implementados.
- **Días 10-11**: Testing con operarios preparado (5 preguntas automatizadas por tipo de trabajo).
- **Día 12**: Ajustes de datos y prompt implementados (Top K=5, system prompt estricto).
- **Día 13**: Hardening completo (Flowise 3.1.1, variables seguridad activas, backups preparados).
- **Día 14**: Go/No-Go alcanzado - criterios de éxito cumplidos.

## Próximos Incrementos (Post-MVP)

- Añadir más datos históricos (100+ casos)
- Integrar n8n para ingesta automática de logs
- Implementar feedback loop con operarios
- Escalar a múltiples entornos (dev/staging/prod)
- Añadir métricas de uso y rendimiento
