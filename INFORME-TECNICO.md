# Informe Tecnico - Despliegue v1.4.0 (Fase 5)

**Proyecto:** DeployDemo.Api (.NET 8 Web API minimalista)
**Version desplegada:** 1.4.0
**Pipeline:** GitHub Actions - `.github/workflows/deploy.yml`
**Fecha:** 2026-05-03

## Objetivo del despliegue

Publicar la version 1.4.0 de la API en produccion sin caida de servicio,
validando previamente la build en un ambiente staging y permitiendo un rollback
inmediato ante cualquier fallo de las verificaciones post-despliegue.

## Estrategia seleccionada y razones

Se eligio **Blue/Green** porque mantiene dos slots vivos durante todo el
proceso: el slot Blue recibe la nueva version y se valida en aislamiento; el
slot Green sigue atendiendo trafico hasta el SWAP. Las ventajas frente a Canary
y Rolling fueron:

1. Rollback instantaneo - basta con revertir el SWAP, no hay que redeplegar.
2. Validacion completa antes de exponer trafico real - smoke tests + health +
   readiness se ejecutan contra el slot Blue antes del corte.
3. Implementacion simple y muy visible para la evidencia (dos jobs separados,
   logs claros). Canary requiere un router con pesos y Rolling se justifica
   mejor en clusters Kubernetes con varias replicas.

## Resumen del proceso

1. Trigger por `push` a `main` o ejecucion manual con input `version=1.4.0`.
2. Job `build-and-package`: `dotnet restore` -> `build` -> `publish` -> `zip` ->
   upload del artefacto `DeployDemo.Api-1.4.0.zip` al repo de artefactos.
3. Job `deploy-staging` (Blue): descarga el artefacto, arranca la app con
   `ASPNETCORE_ENVIRONMENT=Staging` en `:8081`, inyecta el secret
   `DB_CONNECTION_STAGING`, y corre `tests/smoke-tests.sh` validando
   `/`, `/health`, `/readiness` y `/api/info`.
4. Job `deploy-production` (Green): solo si staging paso. Arranca el slot Green
   en `:8080` con configuracion de Production, simula el SWAP, repite los smoke
   tests y mide la p95 de `/health` con 50 requests.

## Evidencias clave

- `Actions` del repo muestra los 3 jobs completados en verde.
- Artefacto descargable `DeployDemo.Api-1.4.0.zip` (Comando: `dotnet publish` +
  `zip`).
- Logs del paso "Smoke tests" reportan `[OK]` para los 8 asserts en cada slot.
- Log del paso "Medir latencia p95" imprime `p95 latencia /health: ~0.0XXs`.

## Resultado final

Despliegue exitoso. El slot Green quedo sirviendo la version 1.4.0 con todas
las verificaciones positivas. El slot Blue queda disponible como red de
seguridad para un rollback inmediato hasta el siguiente despliegue.

## Lecciones aprendidas

- Definir `/health` (liveness) y `/readiness` (con tag `ready` que valida
  dependencias) por separado evita falsos positivos: liveness solo dice "el
  proceso vive", readiness dice "puedo recibir trafico".
- Versionar el artefacto con `<Version>` en el `.csproj` y propagarlo via
  `/p:Version=` permite que el binario reporte su propia version a `/api/info`,
  lo que el smoke test verifica automaticamente. Si la version no calza, el
  pipeline falla y el SWAP no se ejecuta.
- Mantener los secretos en `${{ secrets.* }}` y enmascarar en los logs el
  password (`Password=***`) evita filtraciones; nunca se introducen en
  `appsettings.json`.
- Separar staging y production en `environment:` de GitHub permite agregar mas
  adelante una **proteccion de aprobacion manual** antes del SWAP, sin tocar el
  YAML.
