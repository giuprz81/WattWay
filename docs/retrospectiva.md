# Retrospectiva del proyecto WattWay

## A. Introducción

Esta retrospectiva evalúa el estado de WattWay a partir de su especificación, documentación, código y pruebas presentes en el repositorio. WattWay es una aplicación Flutter para conductores de vehículos eléctricos en Ecuador, con un backend independiente Dart/Shelf. Su función central es consultar rutas y estimar localmente el efecto energético de cada alternativa; la búsqueda de cargadores cercanos es complementaria y depende de información confiable.

El proyecto ya cuenta con flujos funcionales para el perfil del vehículo y el planificador de rutas, así como lógica conectada para búsqueda cercana. Sin embargo, algunas capacidades dependen de configuración externa o datos que todavía no existen en producción. Esta evaluación distingue implementación, pruebas presentes y validación real; no afirma ejecuciones de pruebas, builds o pruebas físicas que no se comprobaron durante esta inspección.

## B. Aspectos que funcionaron bien

- **Separación de responsabilidades:** Flutter organiza Domain, Data y Presentation. Las reglas energéticas y de compatibilidad permanecen en Domain; adaptadores concretos manejan SharedPreferences, HTTP, el plugin de ubicación y el GeoJSON. `AppDependencies` concentra la composición. La estructura se describe en [`docs/arquitectura.md`](arquitectura.md) y se observa en `lib/domain/`, `lib/data/`, `lib/presentation/` y `lib/app/app_dependencies.dart`.
- **Cliente y servidor desacoplados:** el backend Dart/Shelf tiene su propio Domain, Application, HTTP e Infrastructure. Flutter consume el contrato de rutas mediante HTTP/JSON. La clave de Google Routes se configura en el servidor y no en el código de Flutter.
- **Contratos y dependencias sustituibles:** repositorios de Domain aíslan los casos de uso de las implementaciones. Las pruebas usan repositorios falsos, gateways de ubicación falsos y clientes HTTP simulados. El proveedor de Google puede probarse sin llamadas reales al servicio.
- **Cálculo energético propio:** `RouteEnergyEstimator` utiliza la distancia recibida, el consumo y capacidad del perfil y los porcentajes de batería. Mantiene por separado el déficit, la posibilidad de llegar y el cumplimiento de la reserva. `RouteComparison` compara duración y energía estimada; no depende de una predicción energética de Google.
- **Desarrollo incremental y revisión:** la documentación registra decisiones por fases, restricciones y pendientes. La bitácora de IA reconoce que los planes y cambios asistidos necesitaron revisión, pruebas y correcciones humanas.
- **Tratamiento explícito de datos desconocidos:** en el catálogo, la ausencia de datos de conectores o acceso no se convierte automáticamente en confirmación. Las reglas y pruebas distinguen incompatibilidad conocida de compatibilidad desconocida.

Estos aspectos describen estructura y pruebas presentes; no equivalen por sí mismos a una certificación de calidad ni a resultados de ejecución recientes.

## C. Dificultades encontradas

- **Integración con Google Routes:** obtener rutas reales requiere configurar `WATTWAY_BACKEND_BASE_URL` en Flutter y `GOOGLE_ROUTES_API_KEY` en el backend. La clave no puede distribuirse con el cliente. Sin la configuración necesaria, la aplicación presenta estados de error controlados; las pruebas sustituyen el proveedor o el cliente HTTP. La configuración, cuota y disponibilidad del servicio siguen siendo factores externos.
- **Permisos y plataformas:** la adquisición de ubicación es puntual y usa Geolocator. Web y Windows no exponen exactamente el mismo flujo de permisos; el datasource evita tratar cualquier estado Web `denied` como una denegación definitiva. Las pruebas con gateways falsos comprueban traducción de errores, pero no sustituyen la validación en navegador, sistema operativo y dispositivos de distribución.
- **Falta de datos de estaciones:** el asset `assets/data/charging_stations.geojson` contiene `features: []`. Hay un inventario de investigación separado en `research/quito_charging_station_research.json`, pero no es consumido por la aplicación ni equivale a un catálogo operativo. Por eso la lógica de búsqueda puede devolver legítimamente una lista vacía.
- **Diseño responsivo y límites:** el formulario de rutas requirió corregir un desbordamiento en anchos pequeños y verificar la separación de etiquetas y porcentajes. Las pruebas actuales incluyen distintos anchos de viewport. También se añadieron casos de listas vacías, empates, reservas exactas y errores numéricos para evitar conclusiones engañosas.
- **Coherencia documental:** la funcionalidad evolucionó por varias fases y documentos. La dificultad es mantener sincronizados requisitos, contrato API, arquitectura, seguridad, investigación y estado real sin convertir propuestas futuras en capacidades actuales. `spec/spec.md` y `docs/arquitectura.md` separan explícitamente esos estados.

No se registran incidentes de producción ni resultados de pruebas físicas, porque no se encontró evidencia que los respalde.

## D. Aprendizajes técnicos

### Clean Architecture y separación de sistemas

Los contratos de negocio en Domain permiten que Data implemente almacenamiento, catálogo o servicios externos sin que las reglas dependan de Flutter o HTTP. Presentation coordina casos de uso y estado. El backend es otro paquete, con límites propios; compartir responsabilidades mediante un contrato HTTP no requiere compartir clases de Flutter. `AppDependencies` hace visible dónde se construyen implementaciones concretas. MVVM se usa en planificación y búsqueda cercana, pero no de forma uniforme en todas las páginas.

### Geolocalización y permisos

La ubicación del dispositivo es un dato condicionado por permisos y capacidades de plataforma. La experiencia debe explicar y representar fallos como permiso denegado, servicio desactivado y timeout. Para la búsqueda actual basta una posición puntual; el seguimiento continuo o en segundo plano elevaría el alcance y las obligaciones de privacidad sin resolver una necesidad implementada.

### Mapas, OpenStreetMap y Haversine

`flutter_map` dibuja capas y marcadores, pero necesita una fuente de teselas configurada. Los datos de OpenStreetMap y el servidor público que entrega tiles son servicios distintos: la atribución, términos de uso y disponibilidad del servidor deben revisarse por separado. WattWay usa el tileserver público OSM como configuración de desarrollo y todavía no selecciona el proveedor de release.

`GeodesicDistanceCalculator` aplica Haversine sobre una esfera para obtener distancia en línea recta entre coordenadas. Esa medida sirve para filtrar candidatos por radio y no debe presentarse como distancia vial. Además, una coordenada numéricamente válida no acredita que el punto corresponda a la ubicación física del cargador.

### Energía y compatibilidad

La estimación energética se basa en la distancia de una ruta y el consumo promedio configurado, con capacidad útil, batería inicial y reserva. Es una estimación, no una predicción exacta del consumo real: el modelo no incorpora elevación, regeneración ni tráfico energético. El cálculo de déficit respecto de la reserva debe mantenerse distinto del saldo estimado de batería al llegar.

La compatibilidad de conectores también depende de la calidad del inventario. Una coincidencia conocida puede confirmar compatibilidad según los registros; un inventario vacío, parcial o no clasificable no permite concluir incompatibilidad. La lógica tampoco implica que un cargador esté operativo o disponible en tiempo real.

### Pruebas y contratos

Las pruebas unitarias son útiles para reglas y fronteras numéricas; las pruebas de widgets verifican estados y restricciones de layout; los mappers y repositorios se comprueban con fixtures y respuestas simuladas. El backend prueba el formato de sus endpoints y la traducción de errores con un proveedor falso y un `MockClient`. Esta estrategia evita depender de Google durante pruebas, aunque no acredita comportamiento en una red o dispositivo de producción. La existencia de suites en el repositorio no significa que hayan sido ejecutadas en esta retrospectiva.

## E. Uso de inteligencia artificial

Codex se utilizó como asistente para inspección, diseño, implementación, revisión y documentación, según el historial conversacional y [`docs/bitacora_ia.md`](bitacora_ia.md). La evidencia disponible no permite asignar cada cambio a una respuesta concreta ni verificar un modelo específico. Los ejemplos de prompts de la bitácora se presentan como resúmenes, no como transcripciones literales.

El aprendizaje principal es que una explicación convincente no demuestra que la implementación sea correcta ni que una sugerencia haya sido aprobada. La revisión humana fue necesaria para contrastar fórmulas, consultar documentación de dependencias, corregir problemas de interfaz, exigir pruebas de casos límite y preservar límites como el catálogo productivo vacío y la comunidad no integrada. La bitácora diferencia esos defectos detectados en trabajo asistido de errores que pudieran atribuirse de manera concluyente a una respuesta de IA; no hace esa atribución sin evidencia.

## F. Limitaciones actuales

- El catálogo GeoJSON de producción está vacío. La búsqueda cercana no dispone actualmente de registros productivos de estaciones.
- Los candidatos del inventario de investigación no son datos operativos publicados ni deben mostrarse como estaciones verificadas.
- Las rutas reales dependen de la URL del backend, la configuración de Google Routes, su cuota y su disponibilidad. Sin configuración, no se garantiza una respuesta de rutas.
- La estimación energética es aproximada y no incorpora elevación, regeneración ni ajustes de tráfico energético.
- No hay navegación GPS paso a paso ni seguimiento continuo de ubicación.
- No se insertan paradas de carga automáticamente en una ruta.
- No se dispone de disponibilidad de cargadores en tiempo real.
- El módulo Community tiene modelos, políticas y casos de uso Domain/Application en el backend, pero no autenticación, persistencia, endpoints comunitarios ni integración con Flutter.
- `MapPage`, `ChargingStationsPage` y `CommunityPage` son placeholders. El mapa integrado acompaña la búsqueda cercana; no muestra la ruta del planificador.
- El proveedor de teselas para release está pendiente de decisión y configuración. La URL de desarrollo de OpenStreetMap no constituye una garantía de producción.
- El perfil del vehículo se persiste localmente y no se sincroniza entre dispositivos.

Estas limitaciones están documentadas en `spec/spec.md`, `docs/arquitectura.md`, `docs/api.md` y `docs/seguridad.md`, y se contrastaron con el asset, las páginas y los adaptadores correspondientes.

## G. Mejoras futuras priorizadas

Las prioridades siguientes son recomendaciones para el trabajo posterior, no compromisos ya implementados.

### 1. Necesarias para una versión funcional y confiable

1. **Publicar un catálogo inicial verificado:** resolver política de elegibilidad, coordenadas, identificadores, procedencia y revisión de cada registro antes de incorporarlo al GeoJSON de producción. Comenzar con una cobertura declarada y respaldada, no con una promesa nacional.
2. **Completar la configuración de release:** elegir proveedor de teselas y confirmar atribución, condiciones de uso, privacidad y disponibilidad. Validar la adquisición de ubicación y permisos en las plataformas de distribución previstas.
3. **Preparar el backend para exposición real:** configurar HTTPS en el despliegue, gestión de secretos, límites de uso, cuotas y monitoreo antes de exponer la clave o el endpoint públicamente. La API no tiene autenticación ni rate limiting entrante en el código inspeccionado.
4. **Verificar de extremo a extremo con configuración controlada:** probar backend, proveedor y cliente en entornos autorizados con una clave gestionada fuera del cliente. Registrar errores y resultados reales sin publicarlos como verificados hasta revisar las fuentes.
5. **Mantener pruebas reproducibles y reportes:** ejecutar Flutter/backend tests, análisis estático y builds en los entornos objetivo al preparar una entrega; conservar reportes fechados y separar la cobertura Flutter de la del backend.

### 2. Mejoras de producto

1. Reemplazar `MapPage` y `ChargingStationsPage` por flujos funcionales cuando exista un catálogo curado y se haya aprobado su comportamiento de acceso y verificación.
2. Mejorar la explicación de incertidumbre de la estimación energética y de la vigencia/procedencia de datos de estaciones.
3. Definir objetivos medibles de rendimiento y disponibilidad antes de usarlos como criterios de aceptación.

### 3. Mejoras avanzadas o fuera del MVP

1. Evaluar cálculo energético con elevación y regeneración únicamente con datos y supuestos verificables.
2. Diseñar navegación y paradas de carga automáticas como funcionalidades separadas, con validación de compatibilidad, autonomía y datos de ruta suficientes.
3. Diseñar disponibilidad en tiempo real, reservas o pagos solo con proveedores y acuerdos apropiados; estas capacidades no forman parte del estado actual.
4. Completar Community únicamente después de definir catálogo de referencia, autenticación, autorización, persistencia, límites contra abuso, retención y moderación, y conectarlo con Flutter mediante contratos revisados.

## H. Reflexión final

WattWay representa una base funcional con una separación clara entre cliente y backend, reglas de estimación energética propias y una búsqueda cercana preparada para utilizar datos curados. No es aún un producto completo de planificación de viajes con soporte real de electrolineras: el catálogo productivo está vacío, las rutas dependen de configuración externa y algunas páginas siguen siendo placeholders.

El siguiente paso para aumentar la confiabilidad no consiste solo en añadir pantallas. Requiere datos verificables, configuración segura de servicios externos, validación por plataforma y evidencias reproducibles de pruebas y despliegue. La arquitectura y las pruebas presentes ofrecen una base para continuar, mientras que las decisiones pendientes deben resolverse con evidencia y aprobación del producto.

## Evidencias consultadas

- Documentación: [`spec/spec.md`](../spec/spec.md), [`docs/propuesta.md`](propuesta.md), [`docs/arquitectura.md`](arquitectura.md), [`docs/api.md`](api.md), [`docs/seguridad.md`](seguridad.md), [`docs/investigacion.md`](investigacion.md) y [`docs/bitacora_ia.md`](bitacora_ia.md).
- Dominio: `lib/domain/services/route_energy_estimator.dart`, `lib/domain/services/route_comparison.dart`, `lib/domain/services/connector_compatibility_policy.dart` y `lib/domain/services/geodesic_distance_calculator.dart`.
- Integración: `lib/app/app_dependencies.dart`, `lib/data/datasources/geolocator_location_data_source.dart`, `lib/presentation/viewmodels/emergency_charging_view_model.dart`, `lib/presentation/widgets/map_tile_source_config.dart` y `backend/lib/src/`.
- Estado del catálogo y páginas: `assets/data/charging_stations.geojson`, `research/quito_charging_station_research.json`, `lib/presentation/pages/map_page.dart`, `lib/presentation/pages/charging_stations_page.dart` y `lib/presentation/pages/community_page.dart`.
- Pruebas relevantes: `test/features/route_planner/`, `test/domain/services/connector_compatibility_policy_test.dart`, `test/presentation/viewmodels/emergency_charging_view_model_test.dart`, `test/data/` y `backend/test/`.

No se ejecutaron pruebas, builds ni comandos Git para elaborar esta retrospectiva. El documento no afirma resultados nuevos de verificación y no modifica el estado de ninguna funcionalidad.
