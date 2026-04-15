# Guia Completa: Creacion Manual del Chatflow MENTOR

## Paso 1: Acceder a Flowise

1. Abre tu navegador (Chrome, Firefox o Edge).
2. Ve a `http://localhost:12347`.
3. Inicia sesion con:
   - Usuario: `mentor_admin`
   - Contrasena: `M3nt0r_Pr0d_2026!Secure`
4. Deberias ver la pagina principal de Flowise con tus chatflows.

## Paso 2: Crear el Chatflow Base

1. En la pagina principal, haz clic en el boton `Add New Chatflow`.
   - Es un boton azul con un `+` en la esquina superior derecha.
2. Aparecera una ventana emergente.
3. Completa los campos:
   - `Chatflow Name`: `MENTOR`
   - `Description`: `Asistente preventivo para trabajadores de Decoraciones Egea`
4. Haz clic en `Save`.
5. Ahora estaras en el editor de chatflow con el canvas vacio.

## Paso 3: Anadir el Nodo ChatOllama

1. Mira la barra lateral izquierda.
2. En el campo de busqueda, escribe `ChatOllama`.
3. Haz clic en el nodo `ChatOllama` cuando aparezca.
4. Arrastralo al area blanca del canvas.
5. Se abrira el panel de configuracion a la derecha.
6. Completa exactamente estos campos:
   - `Model Name`: `qwen2.5:14b`
   - `Base URL`: `http://ollama:11434`
   - `Temperature`: `0.2`
   - `Top P`: `0.9`
   - `Max Tokens`: `2048`
7. Deja el resto por defecto.
8. Haz clic en `Save` en la parte superior del panel.
9. El nodo deberia mostrar un check verde.

## Paso 4: Anadir el Nodo Chroma

1. En la paleta de nodos, busca `Chroma`.
2. Arrastralo al canvas, debajo de `ChatOllama`.
3. En el panel de configuracion:
   - `Chroma URL`: `http://chromadb:8000`
   - `Collection Name`: `mentor_cases_v1`
   - `Top K`: `5`
4. Haz clic en `Save`.
5. Verifica el check verde.

## Paso 5: Anadir el Nodo Buffer Memory

1. Busca `Buffer Memory`.
2. Arrastralo al canvas, a la derecha.
3. Configuracion:
   - `Memory Key`: `chat_history`
   - `Session Id`: dejar vacio
4. Haz clic en `Save`.
5. Verifica el check verde.

## Paso 6: Anadir el Nodo Conversational Retrieval QA Chain

1. Busca `Conversational Retrieval QA Chain`.
2. Arrastralo al canvas y colocalo en el centro.
3. En el panel de configuracion, busca la seccion `System Message Prompt`.
4. Haz clic en el campo de texto grande.
5. Pega exactamente este texto:

```text
Rol: MENTOR (soporte operativo). Eres un asistente preventivo para trabajadores de Decoraciones Egea.

Reglas duras:
- No inventes datos. Si el contexto recuperado no contiene evidencia, dilo explicitamente.
- Prioriza prevencion: errores previos, casuistica, checklist antes de ejecutar.
- Responde en espanol (Espana). Sin emojis.

Salida obligatoria (siempre):
1. Riesgos detectados (maximo 5, en orden de gravedad)
2. Casos historicos similares (maximo 3): case_id + que paso + como evitarlo
3. Checklist antes de empezar (maximo 8 items, accionables)
4. Si falta informacion: que dato exacto necesitas para afinar
```

6. Haz clic en `Save`.
7. Verifica el check verde.

## Paso 7: Conectar los Nodos

Importante: las conexiones deben hacerse desde los puntos de salida (`output`) hacia los puntos de entrada (`input`).

1. `ChatOllama` -> `Conversational Retrieval QA Chain`
   - Desde el punto `output` de `ChatOllama`
   - Hasta el punto `Chat Model` del QA Chain
2. `Chroma` -> `Conversational Retrieval QA Chain`
   - Desde `output` de `Chroma`
   - Hasta `Retriever` del QA Chain
3. `Buffer Memory` -> `Conversational Retrieval QA Chain`
   - Desde `output` de `Buffer Memory`
   - Hasta `Memory` del QA Chain
4. Verifica que todas las conexiones aparezcan en verde.

## Paso 8: Guardar y Obtener FLOW_ID

1. Haz clic en `Save Chatflow` en la parte superior.
2. Mira la URL en la barra del navegador.
3. Copia el `FLOW_ID`, que es la parte despues de `/canvas/`.
   - Ejemplo:
     - URL: `http://localhost:12347/canvas/abc123-def456`
     - `FLOW_ID`: `abc123-def456`

## Paso 9: Probar el Sistema

1. Abre PowerShell en la carpeta `mentor-mvp`.
2. Ejecuta:

```powershell
.\scripts\04-test-mentor.ps1 TU_FLOW_ID
```

3. Sustituye `TU_FLOW_ID` por el identificador real.
   - Ejemplo:

```powershell
.\scripts\04-test-mentor.ps1 abc123-def456
```

## Verificacion Final

- El script deberia mostrar `PASS` para las comprobaciones esenciales.
- La latencia ideal debe ser menor de 30 segundos por pregunta.
- Las respuestas deben estar en espanol.
- Las respuestas deben incluir riesgos, casos historicos y checklist.

## Notas Practicas

- `flowise/config/flowise-config.json` no es un chatflow importable; es configuracion general de Flowise.
- Si quieres automatizar la creacion del chatflow por API, usa la plantilla en `flowise/config/mentor-chatflow.api.json`.
- Si algun paso cambia ligeramente en tu version de Flowise, sigue el nombre funcional del nodo aunque la etiqueta visual varie un poco.
