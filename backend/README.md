# WattWay Routes Backend

Backend Dart/Shelf independiente de la aplicación Flutter.

## Requisitos

- Dart SDK compatible con `pubspec.yaml`.
- Una clave de Google Routes API configurada únicamente en el entorno del backend para obtener rutas reales. Sin ella, el servidor inicia y `/health` funciona, pero `POST /api/v1/routes` devuelve `ROUTE_SERVICE_UNAVAILABLE` sin revelar la configuración.

## Instalar dependencias

Desde esta carpeta:

```powershell
dart pub get
```

`.env.example` documenta las variables, pero no se carga automáticamente. Configura las variables en el entorno del proceso que ejecutará Dart. Para desarrollo local en PowerShell:

```powershell
$env:HOST = "127.0.0.1"
$env:PORT = "8080"
$env:ALLOWED_WEB_ORIGINS = "http://localhost:7357"
```

Si se va a probar el endpoint de rutas contra Google, configura además `GOOGLE_ROUTES_API_KEY` en el entorno local o en el gestor de secretos del servidor. No la guardes en Flutter, en el repositorio ni en logs. No es necesaria para iniciar el servidor o probar `/health`.

`HOST` usa `127.0.0.1` por defecto para limitar el acceso al equipo local. En un entorno de contenedor o servidor debe configurarse explícitamente al interfaz de red que requiera ese entorno. `PORT` predeterminado es `8080`.

`ALLOWED_WEB_ORIGINS` es una lista explícita separada por comas. Déjala vacía si no hay un cliente Web que necesite acceso desde otro origen. No admite `*`; el backend no habilita credenciales CORS ni encabezados de autorización.

## Ejecutar el servidor

```powershell
dart run bin/server.dart
```

El arranque informa si falta `GOOGLE_ROUTES_API_KEY`, sin imprimir su valor. Errores de configuración de `HOST`, `PORT` u orígenes permitidos terminan con un mensaje genérico y código de salida de configuración.

## Comprobar el servidor

En otra terminal:

```powershell
Invoke-RestMethod http://127.0.0.1:8080/health
```

La respuesta es `{"status":"ok"}`. Este endpoint comprueba que Shelf está activo y no consulta Google ni depende de la clave.

## Probar planificación de rutas

Con `GOOGLE_ROUTES_API_KEY` configurada en el entorno del servidor, envía el contrato aprobado:

```powershell
$body = '{"origin":{"query":"Quito, Ecuador"},"destination":{"query":"Cuenca, Ecuador"}}'
Invoke-RestMethod -Method Post `
  -Uri http://127.0.0.1:8080/api/v1/routes `
  -ContentType "application/json" `
  -Body $body
```

Este comando contacta Google Routes cuando el servidor tiene una clave configurada. Sin clave, responde de forma controlada con HTTP 503 y `ROUTE_SERVICE_UNAVAILABLE`. El límite del cuerpo de solicitud es 16 KiB; un cuerpo mayor se rechaza como `REQUEST_INVALID`.

## Pruebas y análisis

Las pruebas utilizan proveedores falsos y `MockClient`; no llaman a Google:

```powershell
dart test
dart analyze
```

## Integración local con Flutter Web

Abre dos terminales desde la raíz del proyecto. En la primera, inicia el backend
sin clave para comprobar el manejo controlado del error 503 y permitir `/health`:

```powershell
Set-Location backend
$env:HOST = "127.0.0.1"
$env:PORT = "8080"
$env:ALLOWED_WEB_ORIGINS = "http://localhost:7357"
$env:GOOGLE_ROUTES_API_KEY = ""
dart run bin/server.dart
```

En esa terminal, `ALLOWED_WEB_ORIGINS` debe coincidir exactamente con el host y
puerto del navegador. Para probar la respuesta del backend directamente, desde
otra terminal ejecuta:

```powershell
Invoke-RestMethod http://127.0.0.1:8080/health
$body = @{ origin = @{ query = 'Quito, Ecuador' }; destination = @{ query = 'Cuenca, Ecuador' } } | ConvertTo-Json -Compress
try {
  Invoke-RestMethod -Uri 'http://127.0.0.1:8080/api/v1/routes' `
    -Method Post -ContentType 'application/json' -Body $body -ErrorAction Stop
} catch {
  "HTTP $([int]$_.Exception.Response.StatusCode)"
  $_.ErrorDetails.Message
}
```

La primera solicitud devuelve HTTP 200. La segunda, al estar la clave vacía,
devuelve HTTP 503 con `ROUTE_SERVICE_UNAVAILABLE` y no contacta Google.

En la segunda terminal, desde la raíz del proyecto, inicia Flutter Web en el mismo
puerto fijo incluido en la allowlist:

```powershell
flutter run -d chrome --web-hostname localhost --web-port 7357 --dart-define=WATTWAY_BACKEND_BASE_URL=http://127.0.0.1:8080
```

Registra primero un perfil de vehículo en la aplicación y luego completa origen y
destino en el planificador. Con la clave del backend vacía, Flutter debe mostrar el
mensaje genérico de servicio temporalmente no disponible; no debe mostrar detalles
internos. Para probar rutas reales se debe configurar la clave en el entorno del
backend y retirar la asignación vacía. No configures la clave en Flutter.

No se incluye Dockerfile en esta etapa: el objetivo es la ejecución local y no hay un destino de contenedor definido. Si se añade más adelante, la clave debe seguir inyectándose por entorno o Secret Manager y nunca incluirse en la imagen.
