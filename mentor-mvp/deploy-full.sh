#!/bin/bash
set -euo pipefail

# MENTOR MVP - Script de Despliegue Completo
# Fecha: 2026-04-15
# Versión: 1.0

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Función de logging
log() {
    echo -e "${BLUE}[$(date +'%Y-%m-%d %H:%M:%S')] $1${NC}"
}

success() {
    echo -e "${GREEN}✓ $1${NC}"
}

error() {
    echo -e "${RED}✗ $1${NC}"
}

warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

# Función de verificación
check_command() {
    if ! command -v "$1" &> /dev/null; then
        error "Comando '$1' no encontrado. Instalar $2"
        exit 1
    fi
}

# Verificaciones previas
log "=== VERIFICACIONES PREVIAS ==="

# Verificar comandos requeridos
check_command "docker" "Docker Desktop"
check_command "docker-compose" "Docker Compose"

# Verificar archivos requeridos
required_files=(
    "docker-compose.yml"
    ".env"
    "data/mentor_seed_v1.json"
    "scripts/01-verify-infra.sh"
    "scripts/02-verify-models.sh"
    "scripts/03-seed-chroma.sh"
    "ollama/scripts/init.sh"
)

for file in "${required_files[@]}"; do
    if [[ ! -f "$file" ]]; then
        error "Archivo requerido faltante: $file"
        exit 1
    fi
done
success "Archivos requeridos presentes"

# Verificar puertos libres
check_port() {
    local port=$1
    if lsof -Pi :$port -sTCP:LISTEN -t >/dev/null 2>&1; then
        error "Puerto $port está ocupado"
        exit 1
    fi
}

check_port 12345
check_port 12346
check_port 12347
success "Puertos requeridos libres"

# Verificar espacio en disco (mínimo 20GB)
available_space=$(df . | tail -1 | awk '{print $4}')
if (( available_space < 20971520 )); then  # 20GB en KB
    error "Espacio insuficiente en disco (<20GB disponibles)"
    exit 1
fi
success "Espacio en disco suficiente"

log ""
log "=== INICIANDO DESPLIEGUE ==="

# Paso 1: Limpiar contenedores previos
log "Paso 1: Limpiando contenedores previos..."
docker compose down --remove-orphans 2>/dev/null || true
docker system prune -f >/dev/null 2>&1 || true
success "Contenedores previos limpiados"

# Paso 2: Iniciar servicios Docker
log "Paso 2: Iniciando servicios Docker..."
docker compose up -d

# Esperar que servicios estén corriendo
log "Esperando servicios..."
sleep 10

# Verificar servicios están UP
if ! docker compose ps | grep -q "Up"; then
    error "Servicios no iniciaron correctamente"
    docker compose logs
    exit 1
fi
success "Servicios Docker iniciados"

# Paso 3: Esperar healthchecks
log "Paso 3: Esperando healthchecks..."

# Función para esperar healthcheck
wait_for_healthy() {
    local service=$1
    local max_attempts=60  # 5 minutos máximo
    local attempt=1

    while (( attempt <= max_attempts )); do
        if docker compose ps "$service" | grep -q "healthy\|running"; then
            success "Servicio $service healthy"
            return 0
        fi

        log "Esperando $service... (intento $attempt/$max_attempts)"
        sleep 5
        ((attempt++))
    done

    error "Timeout esperando healthcheck de $service"
    docker compose logs "$service"
    return 1
}

# Esperar cada servicio
wait_for_healthy "chromadb"
wait_for_healthy "ollama"
wait_for_healthy "flowise"

# Paso 4: Verificar modelos Ollama
log "Paso 4: Verificando descarga de modelos..."

# Función para esperar modelos
wait_for_models() {
    local max_attempts=120  # 10 minutos máximo para descarga
    local attempt=1

    while (( attempt <= max_attempts )); do
        if ./scripts/02-verify-models.sh >/dev/null 2>&1; then
            success "Modelos descargados y verificados"
            return 0
        fi

        log "Esperando modelos... (intento $attempt/$max_attempts)"
        sleep 5
        ((attempt++))
    done

    error "Timeout esperando descarga de modelos"
    ./scripts/02-verify-models.sh
    return 1
}

wait_for_models

# Paso 5: Poblar ChromaDB
log "Paso 5: Poblando ChromaDB con datos seed..."
if ./scripts/03-seed-chroma.sh; then
    success "ChromaDB poblado exitosamente"
else
    error "Error poblando ChromaDB"
    exit 1
fi

# Paso 6: Verificaciones finales
log "Paso 6: Ejecutando verificaciones finales..."

if ./scripts/01-verify-infra.sh; then
    success "Verificación de infraestructura exitosa"
else
    error "Verificación de infraestructura fallida"
    exit 1
fi

if ./scripts/02-verify-models.sh; then
    success "Verificación de modelos exitosa"
else
    error "Verificación de modelos fallida"
    exit 1
fi

# Paso 7: Información final
log ""
log "=== DESPLIEGUE COMPLETADO EXITOSAMENTE ==="
success "MENTOR MVP listo para usar"

echo ""
echo "=========================================="
echo "📋 SIGUIENTES PASOS MANUALES:"
echo "=========================================="
echo ""
echo "1. ACCEDER A FLOWISE:"
echo "   URL: http://localhost:12347"
echo "   Usuario: mentor_admin"
echo "   Password: M3nt0r_Pr0d_2026!Secure"
echo ""
echo "2. CONFIGURAR CHATFLOW:"
echo "   - Crear chatflow 'MENTOR'"
echo "   - Seguir CHATFLOW_SETUP.md para configuración exacta"
echo "   - Copiar FLOW_ID de la URL"
echo ""
echo "3. PROBAR FUNCIONAMIENTO:"
echo "   ./scripts/04-test-mentor.sh <FLOW_ID>"
echo ""
echo "4. ENDPOINT PARA ERP:"
echo "   POST http://localhost:12347/api/v1/prediction/<FLOW_ID>"
echo ""
echo "=========================================="
echo ""
warning "IMPORTANTE: La configuración del chatflow en Flowise requiere interacción manual"
warning "Consultar MANUAL_EJECUCION.md para instrucciones detalladas"

log "Script completado en $(date)"

# Mantener contenedores corriendo
log "Manteniendo servicios en ejecución..."
log "Presionar Ctrl+C para detener"
trap 'log "Deteniendo servicios..."; docker compose down' INT
while true; do
    sleep 60
    # Verificar que servicios siguen corriendo
    if ! docker compose ps | grep -q "Up"; then
        error "Servicios se detuvieron inesperadamente"
        docker compose logs
        exit 1
    fi
done</content>
<parameter name="filePath">C:\Users\Usuari\Documents\CLI\Mento-EGEAi\mentor-mvp\deploy-full.sh