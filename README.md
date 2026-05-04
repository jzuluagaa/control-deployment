# DeployDemo - CI/CD Blue/Green con .NET 8 y GitHub Actions

Proyecto de ejemplo para la actividad de despliegue continuo. Implementa una API
.NET 8 minimalista con `/health` y `/readiness`, y un workflow de GitHub Actions
que ejecuta una estrategia **Blue/Green** simulada (build, publish del artefacto
v1.4.0, deploy a slot Blue/staging, smoke tests, swap a slot Green/production y
verificacion post-despliegue).

---

## Estructura

```
DeployDemo/
├── .github/workflows/deploy.yml        # Pipeline CI/CD (Blue/Green)
├── src/DeployDemo.Api/                 # API .NET 8 (Web API minimal)
│   ├── DeployDemo.Api.csproj           # Version 1.4.0
│   ├── Program.cs                      # Endpoints / /api/info /health /readiness
│   ├── appsettings.json                # Config base
│   ├── appsettings.Staging.json        # Override por ambiente (Fase 2)
│   └── appsettings.Production.json     # Override por ambiente (Fase 2)
├── tests/smoke-tests.sh                # Smoke tests post-despliegue (Fase 4)
├── INFORME-TECNICO.md                  # Informe de Fase 5
└── README.md
```

---

## Mapeo a las fases del enunciado

| Fase | Donde se implementa |
|------|---------------------|
| Fase 1 - Preparacion del artefacto | Job `build-and-package` del workflow. Genera `DeployDemo.Api-1.4.0.zip` con `dotnet publish` + `zip`, y lo publica en el repo de artefactos de GitHub. |
| Fase 2 - Configuracion por ambiente | `appsettings.Staging.json` y `appsettings.Production.json`, variable `ASPNETCORE_ENVIRONMENT` en cada job, secret `DB_CONNECTION_*` inyectado por `${{ secrets.* }}` (no esta en el codigo). |
| Fase 3 - Estrategia Blue/Green | Jobs `deploy-staging` (slot Blue) y `deploy-production` (slot Green). El job de produccion depende del staging y simula el SWAP. |
| Fase 4 - Verificacion post-despliegue | `tests/smoke-tests.sh` corre contra cada slot: GET /, /api/info, /health, /readiness, y un calculo basico de p95 sobre /health. |
| Fase 5 - Informe tecnico | `INFORME-TECNICO.md`. |

---

## Como subirlo a GitHub y disparar el pipeline

> Asume que ya tienes un repositorio creado (vacio) en GitHub. Si no, creastelo
> en https://github.com/new (sin README, sin .gitignore, sin licencia).

Desde la carpeta `DeployDemo/`:

```bash
git init -b main
git add .
git commit -m "Inicial: API .NET 8 + workflow Blue/Green v1.4.0"
git remote add origin https://github.com/<TU_USUARIO>/<TU_REPO>.git
git push -u origin main
```

Apenas hagas `push`, el workflow se dispara automaticamente. Para ver la
ejecucion: pestania **Actions** del repo. Para forzar una version especifica
manualmente: **Actions -> CI/CD - Blue/Green Deploy -> Run workflow** y escribe
`1.4.0` (o la version que quieras).

### Evidencia de ejecucion

Una vez termine el workflow, descarga estos artefactos para evidencia:

1. Captura de la pestania **Actions** mostrando los 3 jobs en verde:
   `Fase 1 - Build`, `Fase 2 y 3 - Deploy STAGING`, `Fase 3 - SWAP a PRODUCCION`.
2. El artefacto `DeployDemo.Api-1.4.0` descargable desde el run.
3. Logs del paso "Smoke tests" mostrando los `[OK]` y los body de `/health` y
   `/readiness`.
4. Log del paso "Medir latencia p95" con la cifra de p95.

---

## Documentacion del comando del artefacto (Fase 1)

```bash
# Comando exacto que ejecuta GitHub Actions:
dotnet publish src/DeployDemo.Api/DeployDemo.Api.csproj \
  --configuration Release \
  /p:Version=1.4.0 \
  -o ./publish

# Empaquetado:
cd publish && zip -r ../artifacts/DeployDemo.Api-1.4.0.zip .
```

- **Nombre final del artefacto:** `DeployDemo.Api-1.4.0.zip`
- **Repositorio del artefacto:** repositorio de artefactos de GitHub (retencion 30 dias).

---

## Ejecucion local (opcional, para probar antes de subir)

Requiere .NET 8 SDK.

```bash
# Build + run
dotnet run --project src/DeployDemo.Api/DeployDemo.Api.csproj

# Probar endpoints
curl http://localhost:5080/
curl http://localhost:5080/health
curl http://localhost:5080/readiness
curl http://localhost:5080/api/info
```

---

## Manejo de secretos

El workflow lee los secrets `DB_CONNECTION_STAGING` y `DB_CONNECTION_PROD` desde
**Settings -> Secrets and variables -> Actions** del repositorio. Si no estan
definidos, usa un valor por defecto enmascarado para que la demo corra. Nunca se
escriben secretos en el codigo ni en `appsettings.json`.
