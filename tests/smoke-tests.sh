#!/usr/bin/env bash
# ===========================================================
# Smoke tests + health/readiness para Fase 4 (post-despliegue)
# Uso: ./smoke-tests.sh <base_url> <version_esperada> <ambiente>
# Ej:  ./smoke-tests.sh http://localhost:8080 1.4.0 Production
# ===========================================================
set -euo pipefail

BASE_URL="${1:-http://localhost:8080}"
EXPECTED_VERSION="${2:-1.4.0}"
ENV_NAME="${3:-Production}"

pass=0
fail=0

assert() {
  local name="$1"; local cond="$2"
  if eval "$cond"; then
    echo "  [OK]  $name"
    pass=$((pass+1))
  else
    echo "  [FAIL] $name"
    fail=$((fail+1))
  fi
}

echo "================================================================"
echo " Smoke tests contra $BASE_URL  (esperado v$EXPECTED_VERSION / $ENV_NAME)"
echo "================================================================"

# Espera a que el servicio responda (max 30s)
for i in $(seq 1 30); do
  if curl -fsS "$BASE_URL/" > /dev/null 2>&1; then
    echo "Servicio responde tras ${i}s"
    break
  fi
  sleep 1
done

# 1) Endpoint raiz - retorna info basica
ROOT_BODY=$(curl -fsS "$BASE_URL/")
echo "GET /  -> $ROOT_BODY"
assert "GET / retorna 200"            "[ -n \"\$ROOT_BODY\" ]"
assert "GET / contiene la version"    "echo \"\$ROOT_BODY\" | grep -q '$EXPECTED_VERSION'"
assert "GET / reporta el ambiente"    "echo \"\$ROOT_BODY\" | grep -q '$ENV_NAME'"

# 2) /health (liveness)
HEALTH_BODY=$(curl -fsS "$BASE_URL/health")
echo "GET /health  -> $HEALTH_BODY"
assert "/health responde 200"           "[ -n \"\$HEALTH_BODY\" ]"
assert "/health reporta Healthy"        "echo \"\$HEALTH_BODY\" | grep -q 'Healthy'"

# 3) /readiness (verificacion de dependencias)
READY_BODY=$(curl -fsS "$BASE_URL/readiness")
echo "GET /readiness  -> $READY_BODY"
assert "/readiness responde 200"        "[ -n \"\$READY_BODY\" ]"
assert "/readiness reporta Healthy"     "echo \"\$READY_BODY\" | grep -q 'Healthy'"

# 4) /api/info - validacion de version
INFO_BODY=$(curl -fsS "$BASE_URL/api/info")
echo "GET /api/info -> $INFO_BODY"
assert "/api/info contiene v$EXPECTED_VERSION" "echo \"\$INFO_BODY\" | grep -q '$EXPECTED_VERSION'"

echo "----------------------------------------------------------------"
echo " Resultados: $pass OK / $fail FAIL"
echo "----------------------------------------------------------------"

if [ "$fail" -gt 0 ]; then
  echo "Smoke tests FALLARON - rollback recomendado"
  exit 1
fi
echo "Smoke tests OK - despliegue verificado"
