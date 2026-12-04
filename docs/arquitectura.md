# Arquitectura de WattWay

## 1. Introducción y visión general

WattWay es una aplicación Flutter multiplataforma para conductores de vehículos eléctricos en Ecuador. Su función central es solicitar alternativas de ruta y estimar localmente la energía necesaria, la batería aproximada al llegar y el cumplimiento de una reserva. Como capacidad complementaria, incorpora una búsqueda de establecimientos de carga cercanos basada en la ubicación del dispositivo, el perfil del vehículo y los datos disponibles en un catálogo local.

Este documento describe la estructura y los flujos que existen en el código inspeccionado. La especificación funcional de `spec/spec.md` define el alcance y distingue las capacidades actuales de las futuras. En particular, la existencia de lógica de búsqueda no implica que haya estaciones reales publicadas: el catálogo de producción está vacío. Este documento no presenta como implementadas las ampliaciones que siguen pendientes.

La aplicación Flutter y el backend son paquetes independientes. Flutter intercambia datos con el backend de rutas por HTTP y JSON. El backend consulta Google Routes API; la clave de Google permanece en el entorno del servidor.

## 2. Arquitectura general del sistema

Flutter organiza el código mediante Clean Architecture: Domain contiene reglas y contratos, Data contiene adaptadores concretos y Presentation coordina la interfaz. `lib/app/app_dependencies.dart` es el punto de composición que crea esas dependencias y las entrega a la aplicación.

El backend es un servicio Dart/Shelf independiente, organizado en Domain, Application, HTTP e Infrastructure. En la actualidad expone el estado del servidor y la planificación de rutas. No comparte código Dart con Flutter: la integración entre ambos utiliza el contrato HTTP público.

```mermaid
flowchart LR
  subgraph Flutter["Aplicación Flutter"]
    Main["lib/main.dart"] --> Root["AppDependencies.createDefault()"]
    Main --> App["WattWayApp(dependencies)"]
    Root --> App
    Pages["Páginas y widgets"] --> VMs["ViewModels"]
    Pages --> DomainTypes["Entidades y tipos Domain"]
    VMs --> UseCases["Casos de uso Domain"]
    Root --> VMs
    Root --> UseCases
    Root --> DataImpl["Repositorios y datasources Data"]
    UseCases --> Contracts["Contratos y servicios Domain"]
    DataImpl --> Contracts
  end

  subgraph Backend["Servicio backend Dart/Shelf"]
    Handler["HTTP handlers y DTOs"] --> Application["Application\nPlanRoutesUseCase"]
    Application --> ProviderContract["Domain\nRouteProvider"]
    GoogleProvider["Infrastructure\nGoogleRoutesProvider"] --> ProviderContract
  end

  DataImpl -. "HTTP y JSON de rutas" .-> Handler
  GoogleProvider -. "REST computeRoutes" .-> Google["Google Routes API"]
```

En el diagrama, las flechas sólidas representan dependencias de código: el adaptador Data conoce el contrato Domain que implementa. Las flechas punteadas muestran comunicación en ejecución entre sistemas, no imports ni dependencias de compilación compartidas.

## 3. Arquitectura Flutter

### 3.1 Domain

La capa Domain está bajo `lib/domain/` y no depende de Flutter ni de las implementaciones de Data. Sus carpetas tienen estas responsabilidades:

- `entities/`: modelos de negocio, como `VehicleProfile`, `RouteRequest`, `RouteOption`, `ChargingStation`, `ChargingPoint`, `StationConnector` y `GeoCoordinate`.
- `repositories/`: contratos que necesita el negocio, entre ellos `RouteRepository`, `VehicleProfileRepository`, `ChargingStationRepository` y `DeviceLocationRepository`.
- `usecases/`: operaciones del negocio. `PlanRoutesUseCase` obtiene rutas mediante el contrato y coordina su evaluación energética y comparación. `EmergencyChargingSearchUseCase` consulta las páginas del catálogo y forma resultados priorizados.
- `services/`: reglas reutilizables, incluidos `RouteEnergyEstimator`, `RouteComparison`, `ConnectorCompatibilityPolicy`, `EmergencyChargingPriorityPolicy` y `GeodesicDistanceCalculator`.

La estimación energética utiliza la capacidad y el consumo configurados en el perfil, además de la distancia de cada alternativa. La comparación de alternativas se ejecuta localmente. La distancia Haversine representa distancia geodésica en línea recta, no distancia por carretera.

### 3.2 Data

La capa Data está bajo `lib/data/`. Implementa contratos Domain y contiene la integración con almacenamiento, assets, plugins y HTTP:

- `datasources/`: lectura del asset mediante `rootBundle`, persistencia SharedPreferences, acceso al plugin Geolocator y consulta HTTP.
- `models/`: DTOs y modelos de serialización para perfil, catálogo y rutas. Los mappers convierten esos modelos a entidades Domain.
- `repositories/`: implementaciones concretas de los contratos, como `SharedPreferencesVehicleProfileRepository`, `LocalChargingStationRepository`, `GeolocatorDeviceLocationRepository` y `BackendRouteRepository`.

`LocalChargingStationRepository` carga y valida el catálogo completo antes de aplicar filtros, ofrece búsqueda administrativa, por caja y por radio, y mantiene el orden de resultados por ID. Usa el servicio geodésico de Domain para el filtro por radio. Su cursor incluye versión del formato, versión del catálogo, criterios y posición de continuación.

`BackendRouteRepository` valida la solicitud Domain, crea DTOs de transporte, interpreta la respuesta y traduce errores HTTP a fallos semánticos Domain. `HttpRouteDataSource` usa `package:http` y admite un cliente inyectable para pruebas.

### 3.3 Presentation

La capa Presentation está bajo `lib/presentation/`:

- `pages/`: Home, perfil de vehículo, planificador, búsqueda cercana y pantallas informativas.
- `viewmodels/`: coordinación de estado mediante `ChangeNotifier` para planificación y búsqueda cercana.
- `widgets/`: componentes compartidos, etiquetas de conectores, mapa de emergencia y configuración de tiles.
- `theme/`: tema visual Material de WattWay.

`RoutePlannerPage` crea un `RouteRequest` validado y delega en `RoutePlannerViewModel`. El ViewModel carga el perfil, ejecuta el caso de uso, expone los estados de carga/éxito/error y descarta una consulta cuyos datos fueron modificados. La página representa los resultados del caso de uso, sin volver a calcular la energía.

`EmergencyChargingPage` delega la búsqueda en `EmergencyChargingViewModel`. Este coordina la ubicación puntual, la carga del perfil guardado y la búsqueda Domain, e informa estados distintos para permisos, perfil ausente, errores y resultados vacíos.

MVVM se aplica a esos dos flujos, no uniformemente a todas las páginas. `VehiclePage` administra directamente su estado de carga, error y perfil; utiliza los casos de uso de carga y guardado, pero no tiene un ViewModel propio.

`EmergencyChargingMapWidget` representa la ubicación de búsqueda y los resultados que tienen coordenadas válidas. También se pueden ver los resultados en lista. El mapa no consulta el catálogo ni obtiene la ubicación por su cuenta; consume los datos entregados por Presentation.

### 3.4 Composition Root y AppDependencies

`lib/main.dart` crea `AppDependencies.createDefault()` y lo entrega a `WattWayApp`. `AppDependencies` construye y comparte repositorios/casos de uso y ofrece fábricas para los ViewModels. También admite repositorios, datasources, cliente HTTP y URI inyectables, lo cual permite composición controlada en pruebas.

Para rutas, el composition root lee `WATTWAY_BACKEND_BASE_URL` como constante de compilación. Si la URL está presente, construye `HttpRouteDataSource` y `BackendRouteRepository`; si falta, selecciona `UnconfiguredRouteRepository`. La clave de Google no se configura aquí ni en Flutter.

`AppDependencies` importa implementaciones Data y clases de Presentation para ensamblarlas. Ese acoplamiento corresponde al composition root observable; las páginas no construyen repositorios concretos.

## 4. Arquitectura del backend

El paquete independiente está en `backend/`, con código bajo `backend/lib/src/` y el ejecutable en `backend/bin/server.dart`.

### 4.1 Domain

`domain/` contiene `RouteRequest`, `RouteOption`, el contrato `RouteProvider` y fallos semánticos. También contiene las entidades, el contrato de repositorio y la política del módulo comunitario. No contiene un repositorio concreto ni una base de datos comunitaria.

### 4.2 Application

`application/PlanRoutesUseCase` valida los datos de ubicación, llama a `RouteProvider`, valida IDs, distancias y duraciones de las alternativas y devuelve resultados inmutables. Los casos de uso comunitarios `GetStationCommunityReports` y `SubmitCommunityReport` coordinan el contrato comunitario y la política/modelo de Domain, pero no están conectados a HTTP ni a una implementación persistente.

### 4.3 HTTP

`http/` define los DTOs y el handler `POST /api/v1/routes`. Valida JSON y `Content-Type`, limita el cuerpo a 16 KiB, genera un `requestId` y traduce fallos a códigos públicos WattWay. El middleware CORS usa una lista explícita de orígenes permitidos y no habilita credenciales.

`GET /health` devuelve el estado del proceso sin invocar Google Routes. El handler de rutas y el endpoint de salud están definidos en `backend/lib/src/app.dart` y `backend/lib/src/http/routes_handler.dart`.

### 4.4 Infrastructure

`GoogleRoutesProvider` implementa `RouteProvider` mediante una solicitud HTTP saliente a `computeRoutes`. Envía modo `DRIVE`, preferencia `TRAFFIC_AWARE`, alternativas activadas y preferencia regional `EC`; la máscara de campos solicita distancia y duración. `GoogleRoutesResponseMapper` valida y convierte esas métricas. Solo se devuelven las rutas que llegan del proveedor; una respuesta sin rutas se conserva como lista vacía.

La respuesta de Google se transforma al modelo interno del backend y después al DTO público WattWay. El backend genera IDs de alternativas con el índice de la ruta recibida; no son identificadores de Google expuestos como contrato público.

### 4.5 Configuración y arranque

`backend/bin/server.dart` lee variables del entorno del proceso y sirve Shelf en `127.0.0.1:8080` por defecto. `BackendConfig` valida `HOST`, `PORT` y `ALLOWED_WEB_ORIGINS`. `GOOGLE_ROUTES_API_KEY` es opcional para arrancar: si falta, `/health` funciona y la consulta de rutas produce un error controlado de servicio no disponible.

Existe `backend/.env.example`, pero el backend no carga ese archivo automáticamente. La configuración local y los comandos de ejecución están descritos en `backend/README.md`. El código no define autenticación, base de datos ni logging de solicitudes; los mensajes de consola observados se limitan al inicio y al aviso de clave ausente.

## 5. Comunicación Flutter–backend

Flutter envía `POST /api/v1/routes` con consultas de texto de origen y destino. El DTO no incluye perfil, batería inicial ni reserva. El backend interpreta esas consultas y solicita a Google las alternativas; su respuesta contiene `requestId` y rutas con ID, distancia en metros y duración en segundos. Data convierte distancia a kilómetros y duración a `Duration` para `RouteOption`.

Los errores de transporte y códigos públicos se convierten en fallos semánticos del repositorio y luego a estados/mensajes de Presentation. La interfaz no presenta detalles técnicos del proveedor. La integración depende de configurar la URL del backend en Flutter, permitir el origen Web correspondiente cuando aplique y configurar la clave de Google exclusivamente en el servidor.

## 6. Persistencia y gestión de datos

### 6.1 Perfil del vehículo

El perfil se convierte a JSON mediante `VehicleProfileModel` y se guarda como cadena en `SharedPreferencesAsync` bajo la clave `wattway.vehicle_profile.v1`. La abstracción del almacenamiento y el repositorio permiten sustituir el acceso concreto en pruebas. La persistencia pertenece al dispositivo/navegador actual; no hay autenticación, respaldo remoto ni sincronización entre dispositivos.

### 6.2 Catálogo GeoJSON

Flutter consume `assets/data/charging_stations.geojson` como asset empaquetado. `ChargingStationAssetDataSource` lee el archivo y `ChargingStationCatalogModel`/`ChargingStationModelMapper` validan la estructura y la convierten a entidades Domain. `LocalChargingStationRepository` conserva la lectura cargada y aplica criterios, filtros y paginación.

El archivo productivo tiene `catalogVersion: 0.1.0` y `features: []`. La política de publicación y el esquema están documentados en `assets/data/README.md`; la presencia de un dato investigado no lo publica automáticamente.

El archivo `research/quito_charging_station_research.json` es un inventario de investigación con evidencia y pendientes de verificación. No es un datasource de la aplicación, no es leído por el repositorio Flutter y no equivale al GeoJSON de producción. El backend tampoco consume ni comparte el asset Flutter. Por tanto, actualmente hay dos ámbitos separados: la investigación editorial y el catálogo local de ejecución, sin sincronización automática entre ellos ni con backend.

## 7. Integraciones externas

### 7.1 Google Routes API

Solo el backend integra Google Routes. El cliente Flutter no contiene la clave. El proveedor usa `http.Client`, un timeout y field mask limitada a distancia y duración. Las alternativas y su cantidad dependen de la respuesta real de Google; WattWay no agrega rutas sintéticas.

La configuración real depende de `GOOGLE_ROUTES_API_KEY`, de cuotas y disponibilidad del proveedor. El backend está preparado para proveedor falso y cliente HTTP simulado; las pruebas existentes no requieren llamadas reales a Google.

### 7.2 Geolocalización

Flutter usa `geolocator` a través de un datasource de Data. Se solicita una ubicación puntual mediante `getCurrentPosition`, con límite de tiempo y traducción de permisos, servicio desactivado, timeout y errores a fallos semánticos. En Web el datasource sigue un flujo diferente para no confundir las respuestas de permisos del navegador con permiso denegado permanente.

Domain recibe `GeoCoordinate`; no conoce el plugin. La ubicación se usa como centro de la búsqueda y no se conserva como historial en el flujo implementado.

### 7.3 Mapas y tiles

El mapa integrado usa `flutter_map` y `latlong2`. La configuración de tiles está centralizada en `MapTileSourceConfig`: durante debug se utiliza el servidor público estándar de OpenStreetMap; en release se requiere URL y atribución explícitas (`WATTWAY_MAP_TILE_URL`, `WATTWAY_MAP_TILE_ATTRIBUTION` y, opcionalmente, `WATTWAY_MAP_TILE_USER_AGENT`). El código advierte que el servidor público de desarrollo no es una garantía de producción.

La página `MapPage` sigue siendo placeholder; el mapa existente está integrado en la búsqueda cercana y no representa una ruta calculada.

## 8. Diagramas Mermaid

### 8.1 Arquitectura general

El diagrama general de la sección 2 muestra dependencias de código con flechas sólidas y comunicación en ejecución con flechas punteadas.

### 8.2 Flujo de planificación de rutas

```mermaid
sequenceDiagram
  actor Driver as Conductor
  participant Page as RoutePlannerPage
  participant VM as RoutePlannerViewModel
  participant Profile as LoadVehicleProfileUseCase
  participant Plan as PlanRoutesUseCase
  participant Repo as BackendRouteRepository
  participant HTTP as HttpRouteDataSource
  participant API as Backend Shelf
  participant Google as Google Routes API
  participant Rules as EnergyEstimator y RouteComparison

  Page->>VM: loadProfile al inicializar
  VM->>Profile: Cargar perfil local
  Profile-->>VM: VehicleProfile o perfil ausente
  Driver->>Page: Envía origen, destino, batería y reserva
  Page->>VM: findRoutes(RouteRequest)
  VM->>Plan: Solicita cálculo con perfil cargado
  Plan->>Repo: findRoutes con origen y destino
  Repo->>HTTP: Convierte a DTO de request
  HTTP->>API: POST /api/v1/routes, JSON
  API->>Google: computeRoutes
  Google-->>API: Alternativas recibidas
  API-->>HTTP: requestId y rutas WattWay
  HTTP-->>Repo: DTO de response
  Repo-->>Plan: RouteOption
  Plan->>Rules: Estima energía y compara alternativas
  Rules-->>Plan: RouteComparison
  Plan-->>VM: Resultados o lista vacía
  VM-->>Page: Estado y resultados para renderizar
```

La página envía el porcentaje inicial y la reserva al caso de uso Domain; esos valores no se envían en el JSON HTTP. La energía y la comparación se calculan en Flutter con la distancia y el consumo configurado.

### 8.3 Flujo de búsqueda cercana

```mermaid
sequenceDiagram
  actor Driver as Conductor
  participant Page as EmergencyChargingPage
  participant VM as EmergencyChargingViewModel
  participant Location as GetCurrentLocationUseCase
  participant Geo as Geolocator Data
  participant Profile as LoadVehicleProfileUseCase
  participant Search as EmergencyChargingSearchUseCase
  participant Repo as LocalChargingStationRepository
  participant Asset as GeoJSON asset
  participant Policy as Políticas Domain
  participant Map as Lista y mapa integrado

  Driver->>Page: Solicita búsqueda y selecciona radio
  Page->>VM: searchNearbyStations(radio)
  VM->>Location: Solicita ubicación puntual
  Location->>Geo: Obtiene posición del dispositivo
  Geo-->>VM: GeoCoordinate o error semántico
  VM->>Profile: Carga perfil local
  Profile-->>VM: VehicleProfile o perfil ausente
  VM->>Search: Ubicación, perfil y radio
  Search->>Repo: Busca páginas del catálogo
  Repo->>Asset: Lee y valida GeoJSON
  Asset-->>Repo: Features del catálogo
  Repo-->>Search: Página de resultados filtrados
  Search->>Policy: Evalúa compatibilidad y prioridad
  Policy-->>VM: Recomendaciones y candidatos con advertencias
  VM-->>Page: Estado de búsqueda y resultados
  Page->>Map: Renderiza lista o mapa con coordenadas válidas
```

La secuencia describe el flujo existente; el asset de producción actualmente devuelve cero estaciones.

## 9. Decisiones arquitectónicas observadas

| Decisión observada | Evidencia en el repositorio | Justificación que puede deducirse |
|---|---|---|
| Separar Domain, Data y Presentation | Contratos en `lib/domain/repositories/`; implementaciones en `lib/data/repositories/`; UI en `lib/presentation/` | Domain no importa plugins ni tecnologías externas; Data depende de contratos Domain. |
| Centralizar construcción en `AppDependencies` | `createDefault`, parámetros sustituibles y fábricas de ViewModels | Permite escoger implementaciones y sustituir dependencias en pruebas. |
| Mantener DTOs/modelos de transporte fuera de entidades | `lib/data/models/` para perfil, catálogo y API | La serialización pertenece a los adaptadores; las entidades Domain son las consumidas por reglas. |
| Persistir el perfil localmente | `SharedPreferencesAsync` y clave versionada | Es el mecanismo implementado; no hay código de identidad o sincronización remota. |
| Empaquetar un catálogo GeoJSON en Flutter | Asset declarado en `pubspec.yaml` y datasource con `rootBundle` | Permite leer datos locales versionados; el README exige procedencia verificable. No existe sincronización con backend. |
| Ocultar Google Routes tras el backend | La clave se lee en `BackendConfig`; `GoogleRoutesProvider` reside en Infrastructure | La clave no se distribuye con Flutter y el proveedor puede sustituirse en pruebas. |
| Configurar tiles por entorno | `MapTileSourceConfig` usa default de debug y variables para release | El código separa el servidor de desarrollo de una configuración de producción aún no elegida. |
| Probar adaptadores externos mediante inyección | Clientes/proveedores/repo/datasources aceptan implementaciones controladas | Las suites pueden evitar ubicación física, Internet y Google Routes reales. |
| Mantener Community fuera del servicio HTTP actual | Hay Domain/Application, pero `createApp` no registra sus handlers | Conserva reglas en el backend sin declarar funcionalidad accesible al usuario. |

Las justificaciones de la tabla se limitan a lo explícito en código o documentación. No se atribuyen razones de producto que no estén documentadas.

## 10. Limitaciones y decisiones pendientes

### Limitaciones implementadas/operativas

- El catálogo de producción contiene cero features. La búsqueda y su presentación existen, pero no pueden ofrecer estaciones productivas hasta incorporar datos que cumplan el proceso de validación.
- `MapPage` y `ChargingStationsPage` muestran placeholders. El mapa disponible solo acompaña resultados de búsqueda cercana.
- Las rutas dependen de que Flutter reciba `WATTWAY_BACKEND_BASE_URL`, de que el backend esté accesible y de que Google Routes tenga configuración, cuota y disponibilidad.
- El perfil no se sincroniza entre dispositivos o sesiones de almacenamiento distintas.
- Los componentes comunitarios del backend no tienen endpoints, persistencia, autenticación, autorización, validación contra catálogo ni consumidor Flutter. `CommunityPage` sigue siendo placeholder.
- La inspección de archivos de plataforma y la presencia de pruebas no equivalen a una verificación de builds o ejecución en cada sistema.

### Decisiones que siguen abiertas

Según `spec/spec.md`, todavía deben definirse:

1. Si se publicarán establecimientos con acceso `customersOnly` o `unknown`, dado que la política del asset documenta acceso público confirmado.
2. Si el esquema GeoJSON admitirá estaciones sin coordenadas verificadas.
3. Qué identificador representa de forma estable un conector para los reportes.
4. Qué proveedor de tiles se usará en producción y bajo qué condiciones de uso y atribución.
5. Qué proveedor de autenticación, persistencia, autorización, moderación, retención y controles contra abuso se adoptará para Community.
6. Cómo se mantendrán sincronizados catálogo e identificadores entre Flutter y backend.
7. Qué objetivos cuantitativos de rendimiento y disponibilidad se exigirán.
8. Cómo se tratarán reportes asociados con infraestructura todavía no confirmada.

La fuente de alcance y estados funcionales sigue siendo [`spec/spec.md`](../spec/spec.md). Esta arquitectura documenta el estado del código y no transforma esas decisiones pendientes en capacidades implementadas.
