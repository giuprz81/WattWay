# Investigación técnica: geolocalización y cartografía digital en WattWay

**Proyecto:** WattWay, aplicación Flutter para conductores de vehículos eléctricos en Ecuador.  
**Tema:** Integración de Geolocator, OpenStreetMap y `flutter_map` para localizar y representar puntos de interés cercanos.  
**Fecha de consulta de fuentes externas:** 3 de diciembre de 2026.

Este informe distingue los fundamentos técnicos consultados de la implementación que existe en el repositorio. La existencia de pruebas automatizadas se informa como cobertura presente; no se afirma que hayan sido ejecutadas durante la elaboración de este documento.

## A. Tema investigado

La investigación estudia cómo obtener una posición puntual del dispositivo, calcular distancias geográficas y presentar puntos cercanos en un mapa Flutter. Es un tema relevante para WattWay porque el conductor necesita consultar establecimientos de carga próximos a su ubicación y revisar, junto con la distancia, la compatibilidad del vehículo y la calidad de la información disponible.

La funcionalidad observada es una **búsqueda cercana**: solicita una posición, consulta el catálogo local dentro de un radio y representa resultados. No es navegación GPS, no calcula una ruta por calles desde el conductor hasta cada establecimiento y no sigue continuamente los movimientos del usuario.

## B. Fundamentos teóricos

### Geolocalización y permisos

La geolocalización es la obtención de una posición asociada al dispositivo a través de las capacidades que ofrezca la plataforma. La fuente puede variar —por ejemplo, servicios de ubicación del sistema o señales de red— y la API no garantiza por sí sola una precisión determinada ni que la posición recibida sea la posición física exacta. En aplicaciones web, el navegador controla el permiso; la especificación W3C limita la API a contextos seguros y exige el modelo de permisos del agente de usuario [1].

`Geolocator` ofrece operaciones puntuales, comprobación y solicitud de permisos, consulta del estado del servicio y límites de tiempo. Su documentación indica que Web requiere un contexto seguro y que algunas operaciones disponibles en plataformas nativas no están soportadas en Web [2]. Por ello, el código de una aplicación debe tratar permisos denegados, servicios desactivados y errores de adquisición como estados esperables, no como coordenadas utilizables.

### Coordenadas geográficas y WGS 84

Una coordenada geográfica se expresa mediante latitud y longitud angulares. WGS 84 es un sistema geodésico de referencia global utilizado para posicionamiento y cartografía [3]. La Geolocation API web expresa posiciones usando coordenadas WGS 84 [1].

En WattWay, `GeoCoordinate` almacena grados decimales y valida latitud entre −90° y 90°, longitud entre −180° y 180°, y valores finitos. Esa validación comprueba rangos numéricos; no puede confirmar por sí sola el datum, la precisión, la antigüedad ni la procedencia de una coordenada recibida.

### Distancia de Haversine

La fórmula de Haversine calcula el ángulo central entre dos puntos de latitud y longitud sobre una esfera. Con latitudes y longitudes en radianes:

```text
a = sin²(Δφ / 2) + cos(φ₁) · cos(φ₂) · sin²(Δλ / 2)
c = 2 · atan2(√a, √(1 − a))
d = R · c
```

`R` es el radio de la esfera que se usa como aproximación de la Tierra; `d` es una distancia superficial de gran círculo. El informe técnico de NASA consultado describe esta forma de obtener distancia angular y señala que el cálculo asume una Tierra esférica e ignora altitud [4]. No representa la distancia por carretera ni incorpora calles, obstáculos, elevación o condiciones de circulación.

### Mapas, teselas y capas

Un mapa raster basado en teselas obtiene imágenes pequeñas organizadas por nivel de zoom y coordenadas de tesela, comúnmente mediante plantillas `{z}/{x}/{y}`. El widget que dibuja un mapa no es necesariamente el proveedor de datos: `flutter_map` presenta las capas y consume la URL de tiles que se le entrega. La documentación describe `TileLayer` como una capa base y permite apilar capas de elementos, entre ellas marcadores [5].

OpenStreetMap (OSM) proporciona datos cartográficos abiertos y exige atribución a sus colaboradores. El servidor estándar `tile.openstreetmap.org` es un servicio separado de los datos: la OSM Foundation indica disponibilidad de mejor esfuerzo, ausencia de SLA y requisitos de uso, atribución, identificación de cliente y caché [6]. Por tanto, que una aplicación use datos OSM no implica que disponga de un servicio de tiles con disponibilidad garantizada.

Los marcadores son elementos superpuestos a las teselas en una coordenada. En WattWay representan la ubicación usada en la búsqueda y los registros de estación que tienen coordenadas; no crean, verifican ni corrigen la ubicación de la infraestructura.

## C. Aplicación en WattWay

### Obtención de la ubicación

La composición se realiza en [`lib/app/app_dependencies.dart`](../lib/app/app_dependencies.dart). Allí se construyen `GeolocatorLocationDataSource`, `GeolocatorDeviceLocationRepository` y `GetCurrentLocationUseCase`. Presentation recibe el caso de uso, no importa directamente el plugin.

En [`lib/data/datasources/geolocator_location_data_source.dart`](../lib/data/datasources/geolocator_location_data_source.dart), el datasource llama a `Geolocator.getCurrentPosition` con precisión solicitada alta y límite de 15 segundos. En flujo nativo comprueba que el servicio esté activo, consulta el permiso y solicita autorización cuando el estado inicial es denegado. En Web omite las comprobaciones separadas de servicio y permiso y delega la solicitud al resultado de adquisición del navegador; esto evita traducir indiscriminadamente un resultado `denied` de `checkPermission` como denegación definitiva cuando la API de permisos del navegador no está disponible.

El datasource traduce timeout, permiso denegado, servicio desactivado y fallos inesperados a errores semánticos. [`lib/data/repositories/geolocator_device_location_repository.dart`](../lib/data/repositories/geolocator_device_location_repository.dart) valida el par de valores al crear `GeoCoordinate`; coordenadas fuera de rango o no finitas se convierten en un error de ubicación inválida. No se observa uso de stream, `getLastKnownPosition` o seguimiento en segundo plano en este flujo.

### Búsqueda de establecimientos cercanos

`EmergencyChargingPage` solicita un radio entre las opciones visibles de 5, 10, 15, 25 y 50 km. [`EmergencyChargingViewModel`](../lib/presentation/viewmodels/emergency_charging_view_model.dart) coordina la adquisición de ubicación, la carga del perfil persistido y la llamada a `EmergencyChargingSearchUseCase`. Si falla la ubicación o falta el perfil, no continúa con la consulta al catálogo.

[`EmergencyChargingSearchUseCase`](../lib/domain/usecases/emergency_charging_search_use_case.dart) valida un radio positivo finito con máximo de 50 000 m, consulta las páginas del repositorio, elimina duplicados por ID, excluye registros sin coordenadas y aplica la política de compatibilidad y priorización. Recalcula la distancia y vuelve a aplicar el límite del radio para no depender exclusivamente del comportamiento de un repositorio.

[`LocalChargingStationRepository`](../lib/data/repositories/local_charging_station_repository.dart) lee el asset por `ChargingStationAssetDataSource`, valida y convierte todas las features antes de aplicar filtros. En la búsqueda por radio delega a `GeodesicDistanceCalculator` de Domain. La comparación es `distanceMeters <= radiusMeters`, por lo que incluye el punto exactamente en el límite; los resultados se ordenan por ID. La distancia es en línea recta y no se presenta como distancia de conducción.

El archivo de ejecución [`assets/data/charging_stations.geojson`](../assets/data/charging_stations.geojson) contiene `features: []`. El archivo [`research/quito_charging_station_research.json`](../research/quito_charging_station_research.json) es un inventario de investigación independiente; no es leído por la aplicación ni constituye cobertura productiva. Los 31 candidatos de investigación tienen coordenadas ausentes según su propio documento de datos. En consecuencia, la búsqueda está implementada, pero hoy no entrega estaciones reales desde el catálogo de producción.

### Representación con `flutter_map`

[`EmergencyChargingMapWidget`](../lib/presentation/widgets/emergency_charging_map_widget.dart) recibe la ubicación y los resultados ya calculados. Convierte `GeoCoordinate` a `LatLng`, dibuja un marcador para la posición de búsqueda y un marcador por establecimiento con coordenadas válidas. Si un resultado carece de coordenadas, queda fuera del mapa y la interfaz informa ese conteo. Al tocar un marcador se selecciona el candidato y la página muestra su ficha; la pantalla también permite cambiar entre mapa y lista.

El widget no solicita ubicación ni consulta el repositorio. Sus responsabilidades se limitan a representar estado recibido, ajustar la cámara a la posición y los candidatos mapeables, y comunicar la selección al padre.

### Configuración de teselas

[`MapTileSourceConfig`](../lib/presentation/widgets/map_tile_source_config.dart) usa en debug `https://tile.openstreetmap.org/{z}/{x}/{y}.png`, atribución `© OpenStreetMap contributors` e identificador de aplicación para `userAgentPackageName`. En release requiere URL y atribución suministradas mediante `WATTWAY_MAP_TILE_URL` y `WATTWAY_MAP_TILE_ATTRIBUTION`; el identificador se puede configurar mediante `WATTWAY_MAP_TILE_USER_AGENT`. No contiene una clave ni selecciona un proveedor de producción.

`EmergencyChargingMapWidget` crea `TileLayer` solo cuando recibe una configuración. Si no la recibe, muestra el fondo del mapa con marcadores y un aviso de proveedor no configurado; las pruebas del widget no descargan tiles reales. `MapPage` y `ChargingStationsPage` son placeholders: el mapa implementado acompaña la búsqueda cercana, no muestra rutas del planificador.

## D. Decisiones técnicas y justificación

| Decisión observable | Justificación respaldada por el código | Ventaja y límite |
|---|---|---|
| `Geolocator` está encapsulado en un datasource de Data. | `GeolocatorPluginGateway` permite inyectar una fuente falsa; Domain solo recibe `GeoCoordinate` y errores semánticos. | Separa el plugin y facilita pruebas deterministas. El resultado real depende de permisos, servicios del sistema, navegador y condiciones de adquisición. |
| Se obtiene una posición puntual bajo demanda. | El datasource usa `getCurrentPosition` y un límite de 15 s; el ViewModel inicia el flujo ante la acción de búsqueda. | Evita seguimiento innecesario para esta función. No mantiene la posición actualizada si el conductor se desplaza después de buscar. |
| `GeoCoordinate` y Haversine están en Domain. | `GeoCoordinate` no depende de mapas; `GeodesicDistanceCalculator` es reutilizado por el caso de uso y por Data. | Mantiene una sola regla de distancia en línea recta. La esfera es una aproximación y no proporciona una distancia por carretera. |
| `flutter_map` representa tiles y marcadores suministrados desde Presentation. | El widget recibe estado, aplica `TileLayer` condicional y `MarkerLayer`; la búsqueda no está dentro del mapa. | El proveedor se puede configurar sin cambiar la lógica de búsqueda. El cliente no ofrece tiles por sí mismo ni verifica estaciones. |
| OSM público se utiliza en debug, no como proveedor productivo confirmado. | La configuración de release exige una URL y atribución explícitas; el código advierte sobre el servicio de desarrollo. | Permite probar localmente sin una clave de mapas. El servidor público OSM es mejor esfuerzo y su política limita el uso; el proveedor de release sigue pendiente. |

No se encontró evidencia documental de una comparación formal entre Geolocator y otros plugins, entre `flutter_map` y otras bibliotecas, ni entre proveedores de tiles. Por ello, este informe no atribuye alternativas evaluadas ni presenta una selección comercial comparativa. Las justificaciones anteriores son inferencias limitadas a la estructura y configuración actuales.

## E. Resultados obtenidos

### Implementado y con pruebas presentes

- Adquisición puntual mediante Geolocator, timeout, comprobación/solicitud de permisos en flujo nativo y tratamiento específico del flujo Web: [`test/data/datasources/geolocator_location_data_source_test.dart`](../test/data/datasources/geolocator_location_data_source_test.dart). Las pruebas inyectan `_FakeGeolocatorGateway`; no requieren GPS físico.
- Validación de coordenadas finitas y límites latitud/longitud: [`test/domain/entities/geo_coordinate_test.dart`](../test/domain/entities/geo_coordinate_test.dart).
- Búsqueda espacial y distancia Haversine, incluyendo inclusión exacta del radio y exclusión ligeramente fuera: [`test/data/repositories/local_charging_station_repository_test.dart`](../test/data/repositories/local_charging_station_repository_test.dart). Las estaciones se construyen con fixtures sintéticos de prueba.
- Flujo ViewModel para permisos denegados, servicio no disponible, timeout, perfil ausente y errores, con repositorios/casos de uso falsos: [`test/presentation/viewmodels/emergency_charging_view_model_test.dart`](../test/presentation/viewmodels/emergency_charging_view_model_test.dart).
- Representación de ubicación y marcadores, exclusión de candidatos sin coordenadas, atribución configurada y validación previa de coordenadas: [`test/presentation/widgets/emergency_charging_map_widget_test.dart`](../test/presentation/widgets/emergency_charging_map_widget_test.dart). Las pruebas no consultan un proveedor real de tiles.

### Implementado, pero requiere validación externa

- La solicitud real de ubicación y sus permisos en Chrome y Windows dependen del navegador, del sistema, de la configuración del dispositivo y de las condiciones de seguridad de la plataforma. Las pruebas con gateway falso no acreditan una lectura física.
- La descarga, disponibilidad, caché y atribución efectiva de tiles requieren probar el proveedor concreto de release. No existe un proveedor de producción fijado en este código.
- El procesamiento de resultados reales de estaciones no puede validarse con el catálogo actual, porque está vacío. Un test con fixtures demuestra lógica, no cobertura ni veracidad del catálogo.

No se afirma que se hayan realizado pruebas con vehículos en movimiento, GPS físico, estaciones reales o tiles de release durante esta revisión.

## F. Verificación y revisión de resultados de IA

El historial conversacional disponible registra correcciones solicitadas durante el desarrollo asistido. Los casos siguientes están corroborados por la implementación y pruebas actuales; no se afirma que cada defecto pueda atribuirse literalmente a una frase concreta de un modelo. No se consultó el historial Git ni se asignan commits.

| Caso | Contexto y problema detectado | Por qué era incorrecto o riesgoso | Cómo se corrigió y evidencia actual |
|---|---|---|---|
| Déficit energético y reserva | En una revisión se señaló que el déficit mostrado no parecía descontar la reserva mínima. | Comparar solo el consumo con la carga inicial oculta la energía que el conductor desea conservar. También puede confundirse el déficit con el porcentaje estimado de llegada. | Domain calcula energía disponible como carga inicial menos reserva, mantiene separado `energyDeficitKwh` y limita a cero el porcentaje estimado mostrado cuando el balance es negativo. `test/features/route_planner/route_energy_estimator_test.dart` verifica el caso OMODA y rutas exactamente al saldo/reserva. La prueba documenta 21,624 kWh con los valores exactos de entrada codificados, sin afirmar precisión de consumo real. |
| Compatibilidad ante inventario vacío | La revisión identificó que una estación declarada completa pero sin conectores producía una lista vacía; usar `every()` sobre vacío podía resultar en `incompatible`. | Sin conectores identificados no hay evidencia suficiente para concluir incompatibilidad; una decisión negativa habría sido engañosa. | `ConnectorCompatibilityPolicy` exige inventario no vacío y clasificable antes de marcar incompatibilidad. `test/domain/services/connector_compatibility_policy_test.dart` cubre estaciones sin información, datos parciales/no clasificables y coincidencia conocida con otros registros desconocidos. |
| Desbordamiento en el formulario estrecho | Durante la validación en Chrome se reportó un `RenderFlex` horizontal con solo 74 px disponibles; posteriormente se observó que etiqueta y porcentaje quedaban visualmente pegados. | El diseño asumía espacio horizontal aun cuando el ancestro restringía el ancho. Corregir overflow sin comprobar espaciado y puntos de quiebre podía dejar una interfaz ilegible. | El encabezado se adaptó para reorganizar elementos y conservar separación. `test/features/route_planner/route_planner_page_test.dart` verifica anchos 150, 360 y 1280 px, posiciones relativas y ausencia de overflow. Es un caso de revisión de una interfaz generada/asistida, no de geolocalización. |

La evidencia de contexto para estos hallazgos proviene de las solicitudes de auditoría y corrección disponibles en esta conversación y de las rutas de código/pruebas citadas. No se dispone aquí de un registro completo exportado de todas las respuestas generadas ni de Git para reconstruir el estado anterior a cada corrección. Por tanto, puede documentarse el hallazgo y la verificación actual, pero no asignarse un commit ni afirmar causalidad exacta de un modelo específico.

## G. Limitaciones y trabajo futuro

- El catálogo GeoJSON de producción no tiene features; la búsqueda cercana no puede ofrecer cobertura real hasta que se incorporen registros con procedencia y validación adecuadas.
- La ubicación es puntual. No se actualiza al desplazarse y no constituye seguimiento ni navegación.
- Haversine estima una distancia superficial en línea recta. Para mostrar distancia vial o tiempo de viaje se necesitaría un proveedor de rutas; no debe etiquetarse la distancia actual como recorrido por carretera.
- WGS 84 y límites numéricos válidos no demuestran que las coordenadas del catálogo correspondan físicamente al cargador. Algunos registros pueden carecer de coordenadas y, por ello, no aparecen en el mapa.
- La disponibilidad de los permisos y la precisión dependen de la plataforma y del entorno. Para Web la API requiere contexto seguro según W3C y la documentación de Geolocator [1][2].
- El tileserver público de OSM no es un servicio garantizado. La configuración de release y su proveedor, disponibilidad, términos y política de privacidad permanecen por definir.
- Las pruebas actuales sustituyen sensores, asset y servicios mediante fakes/fixtures; no validan datos de estaciones reales ni un despliegue cartográfico.
- `MapPage` y `ChargingStationsPage` no son funcionalidades completas de mapa general y catálogo; se mantienen como placeholders. La vista cartográfica existente está integrada solo en la búsqueda cercana.

Como trabajo futuro, una implementación posterior podría documentar pruebas de permisos en dispositivos/plataformas de distribución, escoger un proveedor de tiles adecuado al uso de release, validar atribución y política de caché, y publicar un catálogo curado con coordenadas verificables. Estas son líneas de trabajo, no capacidades actuales.

## H. Referencias bibliográficas

Consultadas el 3 de diciembre de 2026. Se priorizaron normas y documentación oficial de las tecnologías utilizadas.

Las versiones efectivamente resueltas en `pubspec.lock` son `geolocator 14.1.2` y `flutter_map 8.3.2`. Las referencias web de ambos paquetes son documentación general en línea; pueden corresponder a una versión distinta de la instalada y no se usan como prueba de la versión del proyecto.

1. **World Wide Web Consortium (W3C).** *Geolocation — W3C Recommendation, 24 March 2026.* https://www.w3.org/TR/2026/REC-geolocation-20260324/ — especificación de la API web, permisos, posición y coordenadas WGS 84.
2. **Baseflow.** *geolocator — Flutter package documentation.* Versión resuelta en el proyecto: **14.1.2** (`pubspec.lock`). https://pub.dev/packages/geolocator — página general del paquete; sus instrucciones en línea pueden variar respecto de la versión resuelta.
3. **National Geospatial-Intelligence Agency (NGA), Office of Geomatics.** *World Geodetic System 1984 (WGS 84).* https://earth-info.nga.mil/?action=wgs84&dir=wgs84 — sistema de referencia, coordenadas y parámetros geodésicos.
4. **Hagen, George E.; Guerreiro, Nelson M.; Maddalon, Jeffrey M.; Butler, Ricky W.** *An Efficient Universal Trajectory Language.* NASA/TM-2017-219669, NASA Langley Research Center, septiembre de 2017. En el apéndice B, § B.1 (p. 52 impresa), se define la distancia angular de gran círculo mediante Haversine; § B.2 indica que la conversión a distancia supone una Tierra esférica e ignora altitud. [Registro bibliográfico NASA](https://ntrs.nasa.gov/citations/20170009610) · [PDF, apéndice B](https://ntrs.nasa.gov/api/citations/20170009610/downloads/20170009610.pdf#page=60). La constante de radio medio usada en WattWay es una decisión del código, no un valor que esta referencia verifique.
5. **flutter_map Authors & Maintainers.** *Layers* y *Marker Layer — flutter_map documentation.* Versión resuelta en el proyecto: **8.3.2** (`pubspec.lock`). https://docs.fleaflet.dev/usage/layers y https://docs.fleaflet.dev/layers/marker-layer — documentación web general; no necesariamente corresponde a la versión resuelta.
6. **OpenStreetMap Foundation, Operations Working Group.** *Tile Usage Policy.* https://operations.osmfoundation.org/policies/tiles/ — atribución, identificación, caché, disponibilidad y condiciones del tileserver estándar.
7. **OpenStreetMap.** *Copyright and License.* https://www.openstreetmap.org/copyright — atribución y licencia de los datos OSM.
8. **Flutter.** *Start thinking declaratively.* https://docs.flutter.dev/data-and-backend/state-mgmt/declarative — relación declarativa entre estado y reconstrucción de widgets.

## Evidencias del proyecto consultadas

- **Composición e integración:** `lib/app/app_dependencies.dart`; `lib/data/datasources/geolocator_location_data_source.dart`; `lib/data/repositories/geolocator_device_location_repository.dart`.
- **Dominio espacial y búsqueda:** `lib/domain/entities/geo_coordinate.dart`; `lib/domain/services/geodesic_distance_calculator.dart`; `lib/domain/usecases/emergency_charging_search_use_case.dart`; `lib/data/repositories/local_charging_station_repository.dart`.
- **Presentación y cartografía:** `lib/presentation/pages/emergency_charging_page.dart`; `lib/presentation/viewmodels/emergency_charging_view_model.dart`; `lib/presentation/widgets/emergency_charging_map_widget.dart`; `lib/presentation/widgets/map_tile_source_config.dart`.
- **Datos y pruebas:** `assets/data/charging_stations.geojson`; `research/quito_charging_station_research.json`; `pubspec.yaml`; pruebas referidas en la sección E.
- **Documentación funcional, arquitectónica y de API:** `spec/spec.md`; `docs/arquitectura.md`; `docs/api.md`; `docs/seguridad.md`.

No se ejecutaron comandos Git; por ello, no se atribuyen commits ni se afirma haber verificado el historial de cambios. Tampoco se ejecutaron pruebas ni builds al redactar este documento.
