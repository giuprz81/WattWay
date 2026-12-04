# API de WattWay

## A. Introducción

La API propia de WattWay es un servicio HTTP Dart/Shelf independiente de Flutter. En el código actual publica un endpoint de salud y otro para solicitar alternativas de conducción. El cliente y el servidor intercambian JSON codificado en UTF-8; el backend consulta Google Routes API por su cuenta y devuelve una respuesta con el contrato WattWay.

La API no publica rutas para estaciones ni para reportes comunitarios. Aunque el backend contiene lógica Domain/Application de Community, no hay handlers HTTP que la expongan.

## B. Configuración y ejecución

El paquete del backend requiere Dart SDK `>=3.13.3 <4.0.0`; sus dependencias de ejecución son `shelf` y `http`. Para desarrollo local, desde `backend/`:

```powershell
dart pub get
$env:HOST = "127.0.0.1"
$env:PORT = "8080"
$env:ALLOWED_WEB_ORIGINS = "http://localhost:7357"
dart run bin/server.dart
```

El servidor usa `127.0.0.1:8080` por defecto. Configure `HOST` para la interfaz de red que requiera otro entorno; no se debe asumir que el valor local sirve para un despliegue.

| Variable | Uso y comportamiento |
|---|---|
| `HOST` | Interfaz de escucha. Predeterminado: `127.0.0.1`. Un valor explícitamente vacío es inválido. |
| `PORT` | Puerto de escucha. Predeterminado: `8080`; admite enteros de 1 a 65535. |
| `ALLOWED_WEB_ORIGINS` | Orígenes CORS separados por comas. Predeterminado: lista vacía. Acepta orígenes HTTP(S) válidos, no comodín `*`. |
| `GOOGLE_ROUTES_API_KEY` | Credencial del proveedor externo. Es opcional para iniciar el backend, pero necesaria para obtener rutas reales con la composición predeterminada. |

`backend/.env.example` documenta nombres de variables sin valores secretos. El código no carga automáticamente archivos `.env`: `BackendConfig` lee el entorno del proceso. Mantenga la clave en ese entorno o en un gestor de secretos del servidor; no la configure con `--dart-define` de Flutter ni la incluya en el repositorio.

Para consumir el backend local desde Flutter Web, el origen del navegador debe coincidir con la allowlist, por ejemplo `http://localhost:7357`. La URL del cliente se pasa al compilar/ejecutar Flutter:

```powershell
flutter run -d chrome --web-hostname localhost --web-port 7357 `
  --dart-define=WATTWAY_BACKEND_BASE_URL=http://127.0.0.1:8080
```

Sin `WATTWAY_BACKEND_BASE_URL`, `AppDependencies` selecciona `UnconfiguredRouteRepository` y el cliente no hace una petición HTTP de rutas. Para comprobar solo la disponibilidad local:

```powershell
Invoke-RestMethod http://127.0.0.1:8080/health
```

Los detalles de ejecución se encuentran en `backend/README.md`; las variables y valores predeterminados se implementan en `backend/lib/src/config/backend_config.dart` y `backend/bin/server.dart`.

## C. Endpoints disponibles

### `GET /health`

Comprueba que el servidor Shelf está activo. No invoca Google Routes ni requiere `GOOGLE_ROUTES_API_KEY`.

**Respuesta `200 OK`:**

```json
{"status":"ok"}
```

Los métodos distintos de GET reciben `405 Method Not Allowed` y el encabezado `Allow: GET`. Esa respuesta no utiliza el sobre JSON de errores de rutas.

### `POST /api/v1/routes`

Solicita al backend alternativas de conducción para las consultas de texto de origen y destino. El encabezado `Content-Type` debe ser `application/json`; puede incluir parámetros como `charset=utf-8`.

**Request:** el objeto raíz y cada ubicación deben tener exactamente las claves indicadas. Los valores deben ser strings no vacíos después de quitar espacios. No se admiten claves adicionales. El backend no recibe datos del perfil, batería ni reserva.

```json
{
  "origin": {"query": "Quito, Ecuador"},
  "destination": {"query": "Cuenca, Ecuador"}
}
```

**Respuesta `200 OK`:**

```json
{
  "requestId": "req_123456789_1a2b3c4d",
  "routes": [
    {
      "id": "route-1",
      "distanceMeters": 100000,
      "durationSeconds": 7200
    }
  ]
}
```

`requestId` se genera para la respuesta. Cada alternativa contiene un `id` no vacío y único en esa respuesta, `distanceMeters` como entero no negativo y `durationSeconds` como número no negativo y finito. Google entrega la duración como texto con unidad de segundos; el mapper del backend la convierte a segundos numéricos. El ID `route-1` representa el ordinal asignado por el adaptador a una ruta recibida, no un ID proporcionado por Google.

Una búsqueda sin alternativas es una respuesta correcta:

```json
{"requestId":"req_123456789_1a2b3c4d","routes":[]}
```

#### Preflight CORS

Para clientes de navegador, el middleware maneja `OPTIONS /api/v1/routes`. Devuelve `204 No Content` cuando el origen está permitido y el preflight solicita POST con encabezados admitidos (`accept` y `content-type`). Un origen o preflight no permitido recibe `403 Forbidden`. No es un endpoint de negocio. `GET /health` se atiende antes del middleware CORS y no recibe sus encabezados.

## D. Flujo de planificación de rutas

1. `RoutePlannerPage` reúne origen, destino, batería inicial y reserva. `RoutePlannerViewModel` utiliza el perfil persistido y llama a `PlanRoutesUseCase`.
2. `RoutePlanRequestDto` serializa únicamente `origin.query` y `destination.query`. `HttpRouteDataSource` envía un POST a la URL base configurada más `/api/v1/routes`, con un timeout de 20 segundos.
3. El handler Shelf valida tamaño, tipo de contenido y forma exacta del JSON. `RouteRequestDto` convierte las consultas al modelo de Application. `PlanRoutesUseCase` valida la solicitud y delega en `RouteProvider`.
4. La implementación por defecto, `GoogleRoutesProvider`, envía `computeRoutes` a Google con `travelMode: DRIVE`, `routingPreference: TRAFFIC_AWARE`, `computeAlternativeRoutes: true`, `regionCode: EC` como preferencia regional y field mask `routes.distanceMeters,routes.duration`. La llamada saliente tiene un timeout de 15 segundos y transmite la clave en el encabezado del servidor.
5. `GoogleRoutesResponseMapper` valida las métricas recibidas y convierte duraciones de Google, como `"65.5s"`, a segundos. El backend conserva solo las rutas recibidas; no crea alternativas ni calcula energía. `RouteResponseDto` devuelve ID, distancia en metros y duración en segundos.
6. Flutter valida el DTO y lo convierte a `RouteOption`: metros a kilómetros mediante `distanceMeters / 1000.0`, y segundos a `Duration` con precisión de microsegundos.
7. `PlanRoutesUseCase` calcula localmente la energía con la distancia de cada ruta y el consumo promedio guardado en el perfil; también estima la batería al llegar y compara alternativas. Google Routes no calcula el consumo energético propio de WattWay. La estimación no es una predicción exacta del consumo real.

El contrato público de WattWay no expone campos específicos de Google ni transmite capacidad, consumo o porcentajes de batería al proveedor.

## E. Validaciones y errores

### Validación de request y respuesta

- El cuerpo máximo de `POST /api/v1/routes` es 16 KiB. Un cuerpo mayor recibe `400` con `REQUEST_INVALID`.
- Se requiere `Content-Type: application/json`, JSON parseable y el esquema exacto mostrado arriba.
- Las consultas deben ser strings no vacíos. En caso de error asociado a una ubicación, `details.endpoint` puede indicar `origin` o `destination`.
- El backend valida IDs no vacíos y únicos, distancia entera no negativa y duración finita no negativa antes de responder. El cliente vuelve a validar IDs, distancia y duración, además del rango seguro para convertir la duración a `Duration`.
- `routes: []` es válido; no se interpreta como ubicación inexistente o ambigua.

### Formato de error

Los errores del endpoint de rutas usan este sobre JSON:

```json
{
  "requestId": "req_123456789_1a2b3c4d",
  "error": {
    "code": "REQUEST_INVALID",
    "message": "La solicitud de ruta no es válida.",
    "retryable": false,
    "details": {"endpoint": "origin"}
  }
}
```

`details` se omite si no hay endpoint asociado. El código y mensaje son generados por el backend, no copiados del texto técnico de Google.

| HTTP | Código público | Situación / `retryable` |
|---:|---|---|
| 400 | `REQUEST_INVALID` | Request inválido, JSON malformado, tipo de contenido incorrecto o cuerpo excesivo. `false`. |
| 404 | `REQUEST_INVALID` | Una solicitud distinta de `/health` llega al handler de rutas con un path diferente de `/api/v1/routes`. `false`. |
| 405 | `REQUEST_INVALID` | Se usa un método distinto de POST en el path exacto `/api/v1/routes`; el método OPTIONS se procesa como preflight CORS y responde `204` o `403`. Incluye `Allow: POST, OPTIONS`. `false`. |
| 422 | `LOCATION_NOT_FOUND`, `LOCATION_AMBIGUOUS`, `LOCATION_NOT_DRIVABLE` | Errores semánticos de ubicación. `false`. El DTO/handler los admite, pero el adaptador Google actual no los clasifica desde respuestas del proveedor. |
| 429 | `RATE_LIMITED` | Google devuelve límite de solicitudes. `true`. No representa un limitador de entrada implementado por WattWay. |
| 502 | `ROUTE_SERVICE_INVALID_RESPONSE` | Respuesta Google malformada o métricas inválidas. `true`. |
| 503 | `ROUTE_SERVICE_UNAVAILABLE` | Clave ausente, error de transporte, credenciales rechazadas por Google o proveedor no disponible. `true`. |
| 504 | `ROUTE_SERVICE_TIMEOUT` | Timeout del proveedor. `true`. |
| 500 | `INTERNAL_ERROR` | Error inesperado durante el procesamiento. `false`; los detalles internos no se devuelven. |

Los errores de validación y proveedor de la tabla corresponden a `POST /api/v1/routes`. El `404` se produce cuando una solicitud que no es `/health` llega al handler de rutas por otro path; el `405` corresponde al path exacto `/api/v1/routes` con un método no-POST. `GET /health` se maneja por separado y responde `405` simple a métodos distintos de GET; el preflight CORS permitido o denegado responde `204` o `403` sin el sobre de error de negocio.

Una configuración `HOST`, `PORT` o `ALLOWED_WEB_ORIGINS` inválida impide iniciar el servidor: el proceso imprime un mensaje genérico y asigna código de salida 78; no es una respuesta HTTP. Si falta `GOOGLE_ROUTES_API_KEY`, el proceso sí inicia, `/health` responde normalmente y las solicitudes de rutas reciben `503 ROUTE_SERVICE_UNAVAILABLE`.

## F. Seguridad y limitaciones

- **Clave externa:** `GOOGLE_ROUTES_API_KEY` se lee de `Platform.environment` en backend y se envía a Google desde `GoogleRoutesProvider`. No forma parte de Flutter, del contrato WattWay ni de las respuestas/logs públicos.
- **CORS:** `ALLOWED_WEB_ORIGINS` es una lista explícita de orígenes HTTP(S), separada por comas. No admite `*`; solo se permiten `POST, OPTIONS` y encabezados `accept, content-type`; no se habilitan credenciales. CORS restringe el acceso de navegadores desde otros orígenes, pero no autentica clientes ni bloquea por sí mismo llamadas que no sean de navegador.
- **Host y puerto:** el default `127.0.0.1:8080` limita el servidor al equipo local. Un entorno remoto debe configurar conscientemente la interfaz de escucha y su protección de red.
- **Autenticación y abuso:** no hay autenticación, autorización ni limitador de solicitudes de entrada implementados. El `429` documentado corresponde a una limitación del proveedor traducida por el backend, no a protección contra abuso de WattWay.
- **Disponibilidad:** `GET /health` comprueba la respuesta del proceso, no la conectividad con Google ni la validez de la clave.
- **Alcance:** no hay endpoints de catálogo de estaciones, perfiles de vehículos o reportes comunitarios. La clave y la URL de backend no configuran por sí solas una integración de catálogo.
- **Errores de ubicación:** el contrato y los DTOs permiten códigos semánticos de ubicación, pero `GoogleRoutesProvider` no inspecciona el cuerpo de error de Google para distinguirlos; los errores upstream no clasificados se traducen a códigos genéricos.

## G. Pruebas

Las pruebas relacionadas están presentes en el repositorio; este documento no afirma que se hayan ejecutado durante su redacción.

| Prueba | Cobertura comprobada en el código |
|---|---|
| `backend/test/http/routes_handler_test.dart` | `GET /health`, métodos/path, forma exitosa de respuesta, lista vacía, campos ausentes/extra/tipados incorrectamente, JSON y Content-Type, límite de 16 KiB, traducción de errores, no filtración de detalles y preflight CORS permitido/denegado. Inyecta un `RouteProvider` falso. |
| `backend/test/infrastructure/google_routes_provider_test.dart` | Request `computeRoutes`, headers/campo de máscara, una o varias rutas, respuesta vacía, duración fraccionaria, métricas inválidas, JSON inválido, errores HTTP, timeout, transporte, falta de clave y códigos públicos. Usa `MockClient`; no realiza llamadas a Google. |
| `backend/test/unit/backend_config_test.dart` y `route_error_dto_test.dart` | Defaults, preferencia regional, validación de configuración y mapeo de errores. |
| `test/data/models/route_plan_dto_test.dart` y `route_plan_response_mapper_test.dart` | Serialización del request, parseo de respuestas/errores, conversión de unidades y rechazo de métricas/IDs no válidos. |
| `test/data/repositories/backend_route_repository_test.dart` | Contrato Flutter sobre HTTP simulado, lista vacía, traducción de códigos/status, timeout, transporte y respuesta inválida. Usa `MockClient`. |
| `test/app/app_dependencies_route_data_source_test.dart` | Selección e inyección del datasource HTTP en el composition root. |
| `test/presentation/viewmodels/route_planner_view_model_test.dart` y `test/features/route_planner/route_planner_page_test.dart` | Estados, errores, perfil ausente, resultados vacíos, respuesta obsoleta y presentación del planificador. |

No se observan pruebas que llamen al Google Routes real, validen un despliegue, prueben la comunicación contra un servicio publicado o cubran autenticación, límites de solicitudes propios, métricas operativas o seguridad de producción. Los casos de Community son pruebas de Domain/Application, no pruebas de endpoints.

### Archivos que implementan el contrato

- Backend: `backend/pubspec.yaml`, `backend/bin/server.dart`, `backend/lib/src/app.dart`, `config/backend_config.dart`, `http/routes_handler.dart`, `http/route_request_dto.dart`, `http/route_response_dto.dart`, `http/route_error_dto.dart`, `application/plan_routes.dart`, `infrastructure/google_routes_provider.dart` y `infrastructure/google_routes_response_mapper.dart`.
- Flutter: `lib/app/app_dependencies.dart`, `lib/data/datasources/http_route_data_source.dart`, `lib/data/models/route_plan_request_dto.dart`, `route_plan_response_dto.dart`, `route_api_error_dto.dart`, `route_plan_response_mapper.dart`, `lib/data/repositories/backend_route_repository.dart`, `lib/presentation/viewmodels/route_planner_view_model.dart`, `lib/presentation/pages/route_planner_page.dart`, `lib/domain/usecases/plan_routes_use_case.dart` y `lib/domain/services/route_energy_estimator.dart`.
- Documentación consultada: `backend/README.md`, `backend/.env.example`, `docs/arquitectura.md` y `spec/spec.md`. El `README.md` de la raíz corresponde a la plantilla inicial de Flutter y no define el contrato de API.
