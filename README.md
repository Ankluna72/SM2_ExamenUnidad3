# EXAMEN PRÁCTICO DE LA UNIDAD III — SI-988 SOLUCIONES MÓVILES II

* **Docente:** Dr. Oscar Juan Jimenez Flores
* **Estudiante:** Jefferson Rosas Chambilla (`2021072618`)
* **Tipo de Examen:** **TIPO 4 — Seguridad del repositorio y del pipeline**
* **Repositorio:** [Ankluna72/SM2_ExamenUnidad3](https://github.com/Ankluna72/SM2_ExamenUnidad3)
* **Aplicación evaluada:** Aplicación móvil de Seguridad y Control de Acceso UPT (`Flutter 3.35.3`)

---

## Workflows y Archivos de Seguridad Creados

1. **[`.github/workflows/security.yml`](.github/workflows/security.yml)**
   - **Disparadores:** `push` hacia `main`, `pull_request` hacia `main`, `schedule` semanal (`0 13 * * 1`, equivalente a los lunes a las 08:00 hora de Perú UTC-5) y `workflow_dispatch` (ejecución manual).
   - **Permisos globales:** `contents: read` (principio de mínimo privilegio; únicamente el job `upload-sarif` eleva `security-events: write`).
   - **Concurrencia y límites:** `concurrency` cancelando ejecuciones previas en la misma rama, `timeout-minutes` en todos los jobs y acciones de terceros fijadas al SHA completo de 40 caracteres.
   - **Jobs del workflow:**
     - `secrets`: Escaneo completo del historial Git (`fetch-depth: 0`) con `gitleaks/gitleaks-action`.
     - `dependencies`: Escaneo de dependencias con `aquasecurity/trivy-action` (`--scanners vuln`, severidad `HIGH,CRITICAL`, `--exit-code 1` en formato tabla y generación de `trivy-results.sarif`).
     - `workflows`: Auditoría de seguridad del propio pipeline con `zizmorcore/zizmor-action` (`min-severity: medium`).
     - `build`: Descarga de dependencias, `flutter analyze --fatal-infos --fatal-warnings`, `flutter test` y compilación de APK inyectando `URL_API_UPT` y `DEFAULT_GUARD_PASSWORD` desde GitHub Secrets (`***`).
     - `upload-sarif`: Publicación de los reportes SARIF de Gitleaks y Trivy en la pestaña **Security → Code scanning**.

2. **[`.github/dependabot.yml`](.github/dependabot.yml)**
   - Revisión semanal automática (lunes 08:00 `America/Lima`, con `cooldown` de 7 días) para dependencias `pub` (`/`), `gradle` (`/android`) y acciones de GitHub (`github-actions`).

3. **[`env.example.json`](env.example.json) y archivo local `env.local.json` (ignorado por Git)**
   - Plantilla pública de variables requeridas y configuración local ignorada en `.gitignore` para compilar localmente mediante `--dart-define-from-file=env.local.json`.

---

## Lista de Cambios y Archivos del Proyecto Afectados

| Archivo | Cambio aplicado | Propósito |
|---|---|---|
| `.github/workflows/security.yml` | Creación del pipeline de seguridad | Automatizar detección de secretos, vulnerabilidades, auditoría de workflows, compilación segura y subida SARIF. |
| `.github/dependabot.yml` | Creación de configuración Dependabot | Revisar semanalmente actualizaciones de paquetes Flutter, Gradle y GitHub Actions. |
| `.gitignore` | Exclusión de `env.local.json`, `*.local.json`, `.env*`, `*.sarif` | Evitar versionar archivos de configuración local con URLs o credenciales y reportes temporales. |
| `env.example.json` | Plantilla sin valores reales | Documentar las claves inyectables (`URL_API_UPT`, `DEFAULT_GUARD_PASSWORD`). |
| `lib/core/config/api_config.dart` | Eliminación de URL real hardcodeada | Leer `URL_API_UPT` y `DEFAULT_GUARD_PASSWORD` vía `String.fromEnvironment(...)`. |
| `lib/features/administracion/presentation/screens/gestion_usuarios_screen.dart` | Eliminación de clave por defecto escrita a mano | Usar `ApiConfig.defaultGuardPassword` inyectado en compilación. |
| `test/endpoints_seguridad_integration_test.dart` | Reemplazo de dominio real por `example.invalid` + verificación `ApiConfig` | Garantizar que el código y las pruebas no contengan URLs productivas hardcodeadas. |
| `test/examen_tipo1_test.dart` | Reemplazo de dominio real por `api.example.invalid` | Mantener el repositorio libre de URLs productivas. |

---

## Compilación Local Segura

Para compilar o ejecutar la aplicación localmente sin exponer valores reales en Git:

```powershell
# 1. Copiar la plantilla al archivo local ignorado por Git
Copy-Item env.example.json env.local.json

# 2. Completar los valores reales en env.local.json y ejecutar/compilar:
flutter run --dart-define-from-file=env.local.json
flutter build apk --debug --dart-define-from-file=env.local.json
```
