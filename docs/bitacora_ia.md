# Bitácora de uso de inteligencia artificial en WattWay

## 1. Propósito y alcance de la bitácora

Esta bitácora documenta de forma verificable el uso de asistencia de inteligencia artificial durante el desarrollo y la documentación de WattWay. Su propósito académico es mostrar cómo se incorporó esa asistencia, qué controles se aplicaron y qué límites tiene la evidencia disponible.

La inteligencia artificial se trató como apoyo para analizar, proponer, redactar y modificar artefactos bajo instrucciones de alcance. No sustituyó la responsabilidad del equipo de revisar decisiones, aprobar cambios, validar requisitos ni aceptar resultados. La presencia de una clase o una prueba en el repositorio no se considera por sí sola evidencia de ejecución satisfactoria.

Este documento se basa en los documentos y archivos actuales del repositorio y en el historial conversacional disponible para esta tarea. No se ejecutaron comandos Git; por tanto, la bitácora no atribuye cambios a commits. Tampoco se dispone de un registro exportado completo que permita asignar cada línea de código a una respuesta o modelo específico.

## 2. Herramientas utilizadas

| Herramienta | Uso que puede respaldarse | Límites de la evidencia |
|---|---|---|
| **Codex** | Asistencia al desarrollo y a la documentación de WattWay. El historial de trabajo disponible incluye solicitudes de inspección, diseño, implementación, revisión y redacción; `docs/seguridad.md` también registra el uso de Codex en la preparación de documentación. | No hay un registro completo de generaciones ni una atribución por archivo o línea. |
| **Búsqueda de fuentes técnicas en línea** | Consulta de documentación técnica oficial para la investigación sobre Geolocator, WGS 84, Haversine, `flutter_map` y OpenStreetMap; las fuentes aparecen en `docs/investigacion.md`. | Las referencias respaldan los conceptos citados, pero no prueban por sí mismas el comportamiento de la aplicación. |

No se encontró evidencia suficiente para registrar Gemini u otras herramientas de IA. No se consigna nombre de modelo ni nivel de razonamiento porque no existe un registro verificable de esos datos para todas las interacciones de desarrollo. No se observó integración de un servidor MCP o una herramienta de IA dentro de la aplicación WattWay; el uso documentado corresponde al proceso de trabajo, no a una función del producto.

No se incluyen claves API, credenciales ni datos personales en esta bitácora.

## 3. Flujo de trabajo con IA

El flujo observado en el historial de trabajo siguió, de manera general, estas etapas:

1. **Inspección:** solicitar lectura de la estructura, contratos, capas, pantallas y pruebas antes de proponer cambios.
2. **Diseño:** preparar planes por fases y presentar decisiones y pendientes para revisión antes de implementar cambios de mayor alcance.
3. **Implementación asistida:** encargar cambios acotados a una funcionalidad o capa, con restricciones explícitas sobre archivos, dependencias, plataformas e integraciones externas.
4. **Revisión:** pedir auditorías técnicas, correcciones puntuales y pruebas que cubrieran errores concretos o casos límite.
5. **Documentación:** contrastar especificaciones y arquitectura con el código, y consultar fuentes externas para el tema de geolocalización y cartografía.

La IA pudo producir análisis, propuestas y cambios candidatos. Las decisiones de alcance, las aprobaciones por fase, las correcciones solicitadas y la aceptación de funcionalidades correspondieron a revisión humana. Los documentos vigentes distinguen, por ejemplo, lógica implementada de datos de producción ausentes y de componentes todavía no integrados.

## 4. Prompts representativos

Los siguientes ejemplos son **resúmenes no literales** de instrucciones disponibles en el historial conversacional; no deben citarse como transcripciones exactas:

- Inspeccionar el proyecto y sus contratos antes de proponer una arquitectura, no modificar archivos durante el análisis y esperar aprobación.
- Implementar una funcionalidad limitada a su capa, respetar Clean Architecture, evitar dependencias innecesarias y verificarla con pruebas acordes.
- Auditar un cálculo o un flujo de interfaz sin corregirlo todavía; explicar los hallazgos con rutas de archivos y evidencia.
- Preparar documentación basada en el código real, distinguir lo implementado de lo pendiente y no inventar datos, resultados ni capacidades.
- Revisar fuentes técnicas y documentar los casos en que una primera interpretación o implementación necesitó corrección.

En el historial visible hay instrucciones concretas para las fases del perfil de vehículo, planificación de rutas, catálogo local, búsqueda cercana, geolocalización, backend y documentación. Esta lista representa sus patrones de trabajo; no reproduce la secuencia completa ni todos los prompts del proyecto.

## 5. Decisiones técnicas y supervisión humana

| Decisión o estado | Evidencia y papel de la revisión humana |
|---|---|
| Flutter se organiza en Domain, Data y Presentation, con `lib/app/app_dependencies.dart` como punto de composición. | Se documenta en `docs/arquitectura.md` y se observa en imports, contratos e implementaciones. La migración se solicitó y aprobó por fases; no se atribuye el principio arquitectónico exclusivamente a la IA. |
| Flutter y el backend son paquetes separados y se comunican mediante HTTP/JSON para la planificación de rutas. | Lo describen `docs/arquitectura.md` y `docs/api.md`; el cliente y el servidor implementan sus lados del contrato. La clave de Google se reserva al backend. |
| La energía y la comparación de rutas se calculan localmente en Domain con la distancia y los datos del perfil. | `RouteEnergyEstimator`, `RouteComparison` y las pruebas asociadas muestran esa responsabilidad. El contrato de rutas no envía el perfil ni los porcentajes de batería al servidor. |
| La búsqueda cercana combina ubicación puntual, perfil, políticas de compatibilidad y un catálogo local. | Está conectada en el caso de uso y el ViewModel; la aplicación puede presentar lista y mapa integrado. La revisión humana mantuvo separado el inventario de investigación de los datos publicables. |
| El GeoJSON productivo está vacío. | `assets/data/charging_stations.geojson` contiene `features: []`; `spec/spec.md`, `docs/arquitectura.md` y `docs/investigacion.md` aclaran que el inventario de investigación no es catálogo de producción. No se publicaron candidatos sin evidencia y validación. |
| Community sigue siendo una extensión no disponible para usuarios. | El backend contiene entidades, política y casos de uso Domain/Application; los documentos confirman que no hay endpoints, persistencia, autenticación ni integración con Flutter. Se mantuvo fuera del MVP. |
| El proveedor de tiles para release sigue pendiente. | `MapTileSourceConfig` permite configurar URL y atribución y usa tiles públicos OSM en debug. `spec/spec.md` deja la selección de producción como decisión abierta. |

Estas evidencias reflejan decisiones y límites constatables en el código/documentación. No constituyen un registro completo de quién propuso cada decisión ni de su cronología de commits.

## 6. Errores, sugerencias incorrectas o riesgos detectados

La revisión disponible permite documentar tres problemas concretos surgidos en trabajo asistido. **No hay errores que puedan clasificarse aquí como fallos de IA confirmados**, porque no se conserva el registro íntegro de respuestas y cambios anteriores. No existe evidencia suficiente para afirmar que una frase específica de una respuesta de IA causó cada defecto; por ello, los siguientes se presentan como problemas detectados durante la revisión de implementaciones asistidas, no como errores atribuibles a un modelo determinado.

| Caso | Problema y detección | Corrección y evidencia verificable | Aprendizaje |
|---|---|---|---|
| **Déficit energético y reserva de batería** | Durante la revisión de un resultado de ruta se observó que el déficit aparente no descontaba la reserva mínima. Un cálculo así confundiría energía para llegar con energía disponible sin incumplir la reserva. | `lib/domain/services/route_energy_estimator.dart` calcula `availableEnergyKwh` como batería inicial menos reserva y deriva el déficit por separado del saldo de llegada. `test/features/route_planner/route_energy_estimator_test.dart` incluye el caso OMODA con 21,624 kWh de déficit estimado y pruebas de límites. Son estimaciones basadas en consumo configurado, no una predicción física exacta. | Revisar el significado de cada cantidad y contrastar fórmulas con casos numéricos de borde, en vez de validar únicamente que el código compile. |
| **Compatibilidad con inventario de conectores vacío** | Se detectó que un inventario declarado completo, pero sin conectores registrados, podía acabar clasificado como incompatible por aplicar una condición universal a una lista vacía. La ausencia de evidencia no demuestra incompatibilidad. | `lib/domain/services/connector_compatibility_policy.dart` requiere inventario no vacío y clasificable antes de concluir incompatibilidad. `test/domain/services/connector_compatibility_policy_test.dart` cubre estaciones sin información de conectores, datos parciales/no clasificables y coincidencias conocidas. | Probar explícitamente listas vacías y diferenciar estados negativos de estados desconocidos. |
| **Desbordamiento del formulario en pantallas estrechas** | La validación en Chrome reportó un `RenderFlex` horizontal con solo 74 píxeles disponibles. Una corrección inicial del desbordamiento no resolvió por sí sola la separación visual de etiquetas y porcentajes. | El encabezado responsivo fue ajustado y `test/features/route_planner/route_planner_page_test.dart` comprueba anchos de 150, 360 y 1280 px, disposición y desbordamientos. | Los cambios visuales necesitan pruebas de varios tamaños y revisión de legibilidad, no solo una captura en ancho amplio. |

Los detalles de estos casos y sus limitaciones de atribución también aparecen en la sección F de `docs/investigacion.md`. Sin Git no se verificó la versión anterior de cada archivo ni se identifica un commit correctivo.

## 7. Verificación de resultados

Las verificaciones usadas en el proyecto cumplen propósitos distintos:

- **Pruebas unitarias:** contrastan reglas de Domain, validaciones, cálculos energéticos, comparación, permisos y políticas con entradas controladas.
- **Pruebas de repositorios, DTOs y mappers:** verifican conversiones y contratos con fixtures y clientes HTTP simulados; las pruebas del adaptador Google no requieren una llamada real a Google Routes.
- **Pruebas de widgets y ViewModels:** comprueban estados, interacción, respuestas obsoletas y disposición responsiva con dependencias falsas o controladas.
- **Análisis estático:** permite detectar diagnósticos de Dart/Flutter, pero no reemplaza la comprobación funcional ni la verificación de permisos, proveedores o dispositivos reales.
- **Revisión manual:** contrasta fórmulas, semántica de errores, atribución, alcance y consistencia entre documentación e implementación.

Las rutas de pruebas relevantes incluyen `test/features/route_planner/route_energy_estimator_test.dart`, `test/domain/services/connector_compatibility_policy_test.dart`, `test/features/route_planner/route_planner_page_test.dart`, pruebas de geolocalización bajo `test/data/` y pruebas del backend bajo `backend/test/`. `spec/spec.md` aclara que la existencia de pruebas no significa que se ejecutaran al redactar esa especificación.

No se consignan aquí **213 tests Flutter, 61 tests del backend ni 88,7 % de cobertura**: no se encontró en los documentos inspeccionados un registro verificable de esas cifras. No se ejecutaron pruebas, análisis estático ni builds para elaborar esta bitácora; por ello no se afirma que hayan pasado nuevamente ni que esos porcentajes se hayan reproducido. Si esas cifras se requieren para la entrega, deben acompañarse de reportes fechados y de una definición explícita del alcance de cobertura —en particular, si excluye backend—.

## 8. Limitaciones y buenas prácticas

### Limitaciones de trazabilidad

- La restricción de no ejecutar Git impide comprobar commits, diferencias históricas y autores de cambios.
- No se dispone de una exportación íntegra de las respuestas del asistente, de un registro de prompts completo ni de identificación fiable de modelo y parámetros de razonamiento.
- Las pruebas presentes permiten identificar qué comportamientos se pretende verificar, pero esta bitácora no certifica que se ejecutaran en la revisión actual.
- Los informes de búsqueda cercana no prueban cobertura real: el catálogo productivo está vacío. La lógica de Community tampoco demuestra un servicio disponible, porque no está integrada con HTTP, persistencia, autenticación o Flutter.

### Prácticas de supervisión

1. Tratar código, documentación y explicaciones generadas como propuestas que deben compararse con contratos, fuentes y comportamiento existente.
2. Pedir evidencia concreta: archivo, método, prueba, especificación o fuente externa verificable.
3. Revisar especialmente unidades, límites numéricos, listas vacías, permisos, concurrencia, mensajes de error y tamaños de pantalla.
4. No compartir claves, credenciales, datos personales ni ubicaciones reales en prompts o salidas registradas; mantener secretos fuera del cliente Flutter.
5. Distinguir evidencia de código de pruebas efectivamente ejecutadas y de validación en hardware o proveedores externos.
6. Mantener decisiones pendientes explícitas en vez de dejar que la IA rellene vacíos con supuestos.
7. Revisar dependencias y documentos oficiales por versión; una página web actual no necesariamente corresponde a la versión fijada en el lockfile.

## 9. Conclusión

La asistencia de Codex contribuyó a estructurar análisis, planes de trabajo, implementaciones acotadas, pruebas y documentación. Su utilidad dependió de instrucciones precisas, revisión iterativa y evidencia verificable. Las correcciones de cálculos, compatibilidad y diseño responsivo muestran por qué una salida asistida no debe aceptarse sin comprobar sus casos límite.

La responsabilidad académica y técnica permanece en las personas que definen el alcance, revisan las fuentes, aprueban cambios y deciden si una funcionalidad está lista. Esta bitácora deja constancia tanto de lo que pudo comprobarse como de aquello para lo que faltan historial, reportes o validación externa.

## Evidencias consultadas

- Especificación: [`spec/spec.md`](../spec/spec.md).
- Propuesta ejecutiva: [`docs/propuesta.md`](propuesta.md).
- Arquitectura: [`docs/arquitectura.md`](arquitectura.md).
- Contrato API: [`docs/api.md`](api.md).
- Seguridad: [`docs/seguridad.md`](seguridad.md).
- Investigación sobre geolocalización y sus referencias: [`docs/investigacion.md`](investigacion.md).
- Código de cálculo energético y compatibilidad: `lib/domain/services/route_energy_estimator.dart`, `lib/domain/services/connector_compatibility_policy.dart`.
- Código de interfaz responsiva: `lib/presentation/pages/route_planner_page.dart`.
- Pruebas de los tres casos: `test/features/route_planner/route_energy_estimator_test.dart`, `test/domain/services/connector_compatibility_policy_test.dart`, `test/features/route_planner/route_planner_page_test.dart`.
- Pruebas HTTP del backend: `backend/test/http/routes_handler_test.dart` y `backend/test/infrastructure/google_routes_provider_test.dart`.

El historial Git no fue consultado porque esta tarea prohíbe ejecutar comandos Git. No se modificó código, configuración ni documentación distinta de este archivo.
