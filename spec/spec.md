# Especificación de requisitos de WattWay

**Estado:** borrador para revisión académica  
**Fuente:** diagnóstico del código, documentación disponible y propósito del proyecto descrito por sus responsables.  
**Trazabilidad:** `BASE` identifica requisitos derivados del propósito inicial conocido; `DEV` identifica capacidades incorporadas durante el desarrollo. No se atribuyen fechas ni aprobaciones que no consten en la documentación.

## 1. Identificación y descripción del proyecto

**Nombre:** WattWay  
**Tipo de sistema:** aplicación Flutter multiplataforma con un backend independiente Dart/Shelf.  
**Ámbito geográfico:** Ecuador. La cobertura del catálogo depende de registros reales y verificados; no se asume que todo el país esté cubierto.

WattWay ayuda a conductores de vehículos eléctricos a planificar rutas considerando los datos energéticos de su vehículo y, cuando existen datos confiables, a identificar puntos de carga compatibles cerca de su ubicación.

La aplicación organiza Flutter en Domain, Data y Presentation. El backend actual expone un servicio de estado y un endpoint de planificación de rutas. Las reglas de estimación energética y compatibilidad están en Domain; los proveedores externos y el acceso a datos quedan en las capas externas.

## 2. Problema y justificación

Un conductor de vehículo eléctrico necesita estimar si puede completar un trayecto con la energía disponible y conocer la reserva esperada al llegar. También necesita identificar puntos de carga compatibles cuando estén disponibles datos verificables.

La distancia y el tiempo de una ruta no bastan para estimar su viabilidad energética. WattWay usa la capacidad y el consumo del vehículo para calcular energía requerida, batería de llegada y déficit respecto de una reserva. La búsqueda cercana complementa esa planificación, pero depende de ubicación, perfil y datos de estaciones de calidad suficiente.

El catálogo de producción está vacío. Por tanto, aunque existe lógica para buscar y representar estaciones, actualmente no se puede afirmar que WattWay ofrezca resultados reales de electrolineras.

## 3. Objetivos

### 3.1 Objetivo general

Ayudar a conductores de vehículos eléctricos en Ecuador a planificar trayectos con estimaciones energéticas basadas en su vehículo y facilitar la búsqueda de puntos de carga compatibles cuando existan registros confiables.

### 3.2 Objetivos específicos

1. Permitir registrar, editar y conservar localmente un perfil de vehículo eléctrico.
2. Consultar alternativas de conducción entre un origen y un destino mediante el backend.
3. Estimar el consumo energético de cada alternativa y la batería al llegar, considerando la reserva elegida.
4. Comparar las rutas recibidas con criterios transparentes de duración y consumo estimado.
5. Permitir búsquedas cercanas basadas en una ubicación puntual, el perfil del vehículo y un catálogo trazable.
6. Evitar que datos desconocidos, incompletos o no verificados se presenten como hechos confirmados.

## 4. Usuarios objetivo

- **Conductor de vehículo eléctrico:** usuario principal; registra su vehículo, planifica rutas y puede buscar carga cercana.

El proyecto no define todavía cuentas de usuario, operadores del catálogo ni moderadores comunitarios. No se atribuyen esos roles al MVP actual.

## 5. Alcance del MVP

### 5.1 Alcance funcional previsto

- Registro, edición, consulta y persistencia local del perfil del vehículo.
- Ingreso de origen y destino como consultas de texto.
- Selección de batería inicial y reserva mínima de llegada.
- Consulta de rutas mediante el backend WattWay y presentación de las alternativas efectivamente recibidas.
- Estimación de energía necesaria, batería estimada al llegar, déficit y cumplimiento de la reserva.
- Comparación de alternativas por duración, energía estimada y criterio equilibrado.
- Búsqueda de puntos de carga cercanos usando ubicación puntual, radio y conectores del perfil, cuando el catálogo contenga datos confiables.
- Presentación en lista y mapa integrado de los resultados de la búsqueda cercana.

### 5.2 Disponibilidad real actual

El perfil y el flujo de rutas tienen implementación y pruebas presentes. El flujo de búsqueda cercana está conectado a Domain y Presentation, pero el asset GeoJSON de producción declara `features: []`. Por ello, la búsqueda puede producir un estado vacío válido, pero no resultados reales del catálogo.

La consulta de rutas requiere configurar `WATTWAY_BACKEND_BASE_URL` en Flutter y `GOOGLE_ROUTES_API_KEY` en el backend para obtener rutas reales. Sin URL, Flutter usa un repositorio no configurado; sin clave, el backend responde con error controlado.

### 5.3 Módulo comunitario

El módulo comunitario se considera una extensión futura/en desarrollo, fuera de la funcionalidad disponible para usuarios del MVP. Existen entidad, políticas y casos de uso de Domain/Application en el backend, con pruebas unitarias. No existen autenticación, almacenamiento persistente, endpoints comunitarios, repositorio concreto ni conexión con Flutter.

## 6. Funcionalidades fuera de alcance

- Navegación GPS paso a paso o seguimiento continuo de ubicación.
- Inserción automática de paradas de carga en una ruta.
- Modelado de elevación, regeneración energética o ajuste energético por tráfico.
- Reservas, pagos o transacciones con estaciones.
- Afirmaciones de disponibilidad operativa en tiempo real sin fuente confiable.
- Publicación o consulta comunitaria disponible al usuario hasta completar autenticación, persistencia, endpoints, catálogo de referencia y moderación.
- Página independiente de mapa o catálogo funcional; actualmente son placeholders.

## 7. Requisitos funcionales

**Estados:** `Implementado y con pruebas presentes` significa que existe flujo conectado y cobertura automatizada en el repositorio; las pruebas no se ejecutaron al redactar este documento. `Parcialmente implementado` indica que el flujo está incompleto o condicionado por datos/configuración. `Diseñado, pero no integrado` indica que hay lógica o contratos sin conexión funcional de extremo a extremo. `Pendiente de definición` indica que falta una decisión de producto.

| ID | Requisito | Procedencia | Estado actual | Criterio |
|---|---|---|---|---|
| BASE-FR-001 | El conductor podrá solicitar una ruta indicando origen y destino. | BASE | Parcialmente implementado: Flutter y backend están conectados si se configura el endpoint. | AC-001 |
| BASE-FR-002 | WattWay tendrá en cuenta las características energéticas del vehículo para evaluar una ruta. | BASE | Implementado y con pruebas presentes; la disponibilidad de rutas depende de configuración externa. | AC-002 |
| BASE-FR-003 | WattWay facilitará la identificación de puntos de carga compatibles cercanos cuando existan datos confiables. | BASE | Parcialmente implementado: lógica de búsqueda conectada, catálogo de producción vacío. | AC-003 |
| DEV-FR-001 | El conductor podrá registrar y editar marca, modelo, batería útil, consumo promedio y uno o más conectores compatibles. | DEV | Implementado y con pruebas presentes. | AC-004 |
| DEV-FR-002 | Año y potencias AC/DC serán opcionales; si se selecciona “Otro”, se requerirá su nombre. | DEV | Implementado y con pruebas presentes. | AC-005 |
| DEV-FR-003 | El perfil se guardará localmente y podrá recuperarse al volver a abrir la aplicación en el mismo almacenamiento local. | DEV | Implementado y con pruebas presentes; no se sincroniza entre dispositivos. | AC-006 |
| DEV-FR-004 | La solicitud de ruta admitirá porcentajes de batería inicial y reserva entre 0 y 100; no se consultarán rutas si faltan perfil, origen o destino. | DEV | Implementado y con pruebas presentes. | AC-007 |
| DEV-FR-005 | Flutter enviará al backend únicamente las consultas de texto de origen y destino según el contrato aprobado. | DEV | Implementado y con pruebas presentes. | AC-008 |
| DEV-FR-006 | WattWay mostrará únicamente las alternativas devueltas por el proveedor; una lista vacía será un resultado válido. | DEV | Implementado y con pruebas presentes. | AC-009 |
| DEV-FR-007 | Por alternativa, WattWay calculará energía requerida, batería estimada al llegar y déficit respecto de la energía disponible para conservar la reserva. | DEV | Implementado y con pruebas presentes. | AC-010 |
| DEV-FR-008 | WattWay indicará separadamente si alcanza la energía para llegar y si se conserva la reserva; no declarará viable una ruta que incumpla el criterio. | DEV | Implementado y con pruebas presentes. | AC-011 |
| DEV-FR-009 | La comparación identificará ruta más rápida, menor consumo estimado y equilibrada; detectará empates y no asignará una etiqueta comparativa a una ruta única. | DEV | Implementado y con pruebas presentes. | AC-012 |
| DEV-FR-010 | El conductor podrá iniciar una búsqueda cercana con ubicación puntual y radio permitido por la interfaz. | DEV | Parcialmente implementado: geolocalización y caso de uso existen, pero no hay registros productivos. | AC-013 |
| DEV-FR-011 | La búsqueda cercana usará perfil, compatibilidad, acceso y verificación de infraestructura para separar recomendaciones de candidatos con advertencias. | DEV | Parcialmente implementado: lógica conectada y probada con fixtures; catálogo de producción vacío. | AC-014 |
| DEV-FR-012 | Los resultados de búsqueda cercana podrán presentarse en lista y en un mapa integrado; solo los registros con coordenadas válidas se representarán como marcadores. | DEV | Parcialmente implementado: existe mapa integrado, sujeto a datos y proveedor de tiles; la página Mapa independiente es placeholder. | AC-015 |
| DEV-FR-013 | El catálogo local será versionado, validado y trazable; registros malformados no se convertirán silenciosamente en resultados vacíos. | DEV | Implementado y con pruebas presentes; el asset productivo está vacío. | AC-016 |
| DEV-FR-014 | En una fase futura, conductores podrán consultar y publicar reportes comunitarios de estado o acceso vinculados a estación y, cuando sea posible, a un punto de carga. | DEV | Diseñado, pero no integrado ni disponible para usuarios. | AC-017 |
| DEV-FR-015 | La página independiente del catálogo de estaciones y la página general del mapa se consideran ampliaciones futuras, fuera del alcance funcional actual del MVP. | DEV | Pendiente de implementación: las páginas actuales son placeholders y estas ampliaciones no forman parte del MVP actual. | AC-018 |

## 8. Requisitos no funcionales

| ID | Requisito | Procedencia | Estado / verificación | Criterio |
|---|---|---|---|
| BASE-NFR-001 | Las estimaciones energéticas deben derivarse del perfil guardado y de las métricas recibidas; no deben inventarse valores de ruta o estación. | BASE | Verificación de que los cálculos utilizan sus entradas y que los datos externos tienen procedencia identificable. | AC-025 |
| DEV-NFR-001 | La arquitectura mantendrá las dependencias hacia Domain; Domain no importará Flutter, HTTP, SharedPreferences ni implementaciones concretas de Data. | DEV | Verificación por análisis de imports y pruebas de capas. | AC-021 |
| DEV-NFR-002 | La solución mantendrá Windows y Web como plataformas objetivo del proyecto. | DEV | Dependencias y configuración presentes; las pruebas de plugins usan proveedores falsos. No se afirma aquí una prueba manual en cada plataforma. | AC-024 |
| DEV-NFR-003 | Los errores de backend y proveedor no expondrán claves, detalles internos ni trazas al usuario. | DEV | Backend devuelve códigos públicos; mensajes de Presentation son genéricos. | AC-019 |
| DEV-NFR-004 | La clave de Google se mantendrá exclusivamente en el entorno del backend. | DEV | Documentada como `GOOGLE_ROUTES_API_KEY`; no forma parte del cliente Flutter. | AC-019 |
| DEV-NFR-005 | La geolocalización será puntual; no se almacenará ubicación personal como parte del flujo actual. | DEV | El datasource usa `getCurrentPosition`; no hay seguimiento continuo. | AC-020 |
| DEV-NFR-006 | El catálogo conservará versiones, fuentes y validaciones; los datos desconocidos permanecerán desconocidos. | DEV | La elegibilidad de acceso requiere decisión pendiente. | AC-016 |
| DEV-NFR-007 | La configuración de mapas en release deberá especificar proveedor y atribución; el servidor público de desarrollo no se considerará una garantía de producción. | DEV | El proveedor de producción está pendiente de definición. | AC-015 |
| DEV-NFR-008 | Los servicios externos podrán sustituirse por falsos o clientes HTTP simulados en pruebas. | DEV | Cobertura de sustitución presente en rutas, geolocalización y catálogo. | AC-021 |
| DEV-NFR-009 | No se fijan todavía metas cuantitativas de latencia, disponibilidad ni capacidad. | DEV | Pendiente de definición; no se atribuyen SLO inexistentes. | AC-022 |
| DEV-NFR-010 | Antes de habilitar escrituras comunitarias, deberán definirse autenticación, autorización, límites contra abuso, privacidad y moderación. | DEV | Pendiente; no hay endpoints comunitarios. | AC-023 |

## 9. Criterios de aceptación

Los siguientes criterios corresponden a los requisitos de las secciones anteriores. Los criterios marcados **futuro** no declaran que la función esté disponible hoy.

- **AC-001 — BASE-FR-001:** Con origen y destino válidos y backend configurado, la solicitud llega a `POST /api/v1/routes`; si el backend no está configurado, la interfaz muestra un error comprensible y no presenta resultados inventados.
- **AC-002 — BASE-FR-002:** Con perfil y alternativa de prueba, el resultado energético depende de capacidad, consumo, batería inicial y reserva del perfil/solicitud.
- **AC-003 — BASE-FR-003:** Con catálogo vacío, WattWay informa que no encontró establecimientos y no muestra candidatos de investigación como estaciones publicadas.
- **AC-004 — DEV-FR-001:** Un perfil válido con varios conectores se puede guardar, cargar y editar sin perder sus valores.
- **AC-005 — DEV-FR-002:** Se aceptan valores opcionales ausentes; se rechaza el envío si “Otro” no tiene nombre.
- **AC-006 — DEV-FR-003:** Después de guardar y volver a consultar el mismo almacenamiento local, se recuperan los campos y conectores del perfil.
- **AC-007 — DEV-FR-004:** Porcentajes fuera de rango, campos requeridos vacíos o perfil ausente impiden ejecutar la consulta y generan un estado/mensaje explícito.
- **AC-008 — DEV-FR-005:** La serialización de la solicitud contiene solo `origin.query` y `destination.query`; batería y consumo no se envían al backend.
- **AC-009 — DEV-FR-006:** Si el backend devuelve cero alternativas, la interfaz muestra estado vacío; si devuelve una, muestra esa ruta sin etiquetas de ganadora comparativa.
- **AC-010 — DEV-FR-007:** Para cada alternativa recibida se estima la energía requerida mediante `energía_kWh = distancia_km × consumo_kWh_por_100km / 100`, usando su distancia y el consumo promedio configurado en el perfil. La batería estimada al llegar se calcula a partir de la energía inicial menos esa energía estimada. El resultado es una estimación y no debe interpretarse como una predicción exacta del consumo real.
- **AC-011 — DEV-FR-008:** Si la energía requerida supera la disponible después de descontar la reserva, el déficit se informa y la ruta no se marca como viable con reserva.
- **AC-012 — DEV-FR-009:** La ruta rápida se determina por duración, la de menor consumo por energía estimada y la equilibrada por la puntuación normalizada implementada; los empates se identifican sin proclamar un ganador único.
- **AC-013 — DEV-FR-010:** Ante permiso denegado, ubicación desactivada o timeout, la búsqueda de catálogo no se ejecuta y se presenta el estado correspondiente.
- **AC-014 — DEV-FR-011:** Con fixtures de catálogo, solo coincidencias de conector conocidas se presentan como compatibles; acceso o verificación desconocidos no se presentan como confirmación. La disponibilidad operativa no se infiere.
- **AC-015 — DEV-FR-012 / DEV-NFR-007:** El mapa integrado utiliza la ubicación y candidatos con coordenadas válidas; candidatos sin coordenadas no reciben marcador. En release, si faltan tiles configurados, no se muestra un mapa como si estuviera correctamente servido.
- **AC-016 — DEV-FR-013 / DEV-NFR-006:** El catálogo vacío es válido; un catálogo malformado o con IDs de estación duplicados produce un fallo identificable, no una lista vacía silenciosa. La aplicación no convierte reportes de investigación en registros productivos.
- **AC-017 — DEV-FR-014 (futuro):** Antes de presentar Comunidad como función disponible, el sistema debe permitir consultar/publicar reportes mediante una identidad confiable, persistirlos, validar estación/punto y aplicar las decisiones de moderación y vigencia. Este criterio no está satisfecho actualmente.
- **AC-018 — DEV-FR-015:** La página independiente del catálogo de estaciones y la página general del mapa son ampliaciones futuras fuera del alcance funcional actual del MVP. Solo se considerará satisfecha esta ampliación cuando sus flujos funcionales y pruebas de presentación estén implementados; no se considera funcionalidad disponible hoy.
- **AC-019 — DEV-NFR-003/004:** Ninguna respuesta o mensaje de usuario expone la clave Google ni detalles internos del proveedor; la configuración de la clave ocurre solo en backend.
- **AC-020 — DEV-NFR-005:** La búsqueda obtiene una posición puntual y no inicia un stream ni persiste la ubicación como historial.
- **AC-021 — DEV-NFR-001/008:** Los casos de uso pueden probarse con repositorios falsos y el backend de rutas con proveedores/clientes simulados, sin llamadas externas obligatorias.
- **AC-022 — DEV-NFR-009:** Los objetivos cuantitativos de rendimiento y disponibilidad permanecen explícitamente como pendientes hasta que el responsable del producto los apruebe.
- **AC-023 — DEV-NFR-010:** No se habilita publicación comunitaria pública mientras no haya autenticación, autorización, persistencia, controles de abuso y moderación definidos e integrados.
- **AC-024 — DEV-NFR-002:** Para aceptar una versión candidata se verifican builds de Windows y Web y se documentan los fallos específicos de plataforma; la existencia de configuración por sí sola no se considera una prueba de ejecución.
- **AC-025 — BASE-NFR-001:** Las pruebas de estimación comparan los valores calculados con la capacidad, consumo, distancia, batería inicial y reserva de entrada; los valores de rutas y estaciones proceden de proveedores/catálogos o fixtures identificados, nunca de datos presentados como reales sin fuente.

## 10. Escenarios BDD

Los ejemplos de catálogo en pruebas deben ser fixtures sintéticos y no deben añadirse al asset de producción.

### Perfil del vehículo

```gherkin
Feature: Perfil del vehículo

  Scenario: Guardar y recuperar un perfil
    Given que el conductor ingresa marca, modelo, batería, consumo y conectores
    When guarda el perfil y vuelve a abrir la sección del vehículo
    Then WattWay presenta los mismos valores persistidos localmente

  Scenario: El conector Otro requiere una descripción
    Given que el conductor selecciona el conector "Otro"
    When intenta guardar sin especificar su nombre
    Then WattWay señala el campo requerido y no guarda el perfil
```

### Planificación de rutas

```gherkin
Feature: Planificación de rutas eléctricas

  Scenario: Perfil ausente
    Given que no existe un perfil de vehículo guardado
    When el conductor solicita calcular una ruta
    Then WattWay solicita configurar el vehículo
    And no envía una solicitud de rutas

  Scenario: Ruta devuelta por el backend
    Given que existe un perfil y la solicitud tiene origen, destino y porcentajes válidos
    And el backend devuelve una alternativa
    When WattWay procesa la respuesta
    Then calcula energía requerida y batería estimada al llegar
    And muestra únicamente la alternativa recibida

  Scenario: Ninguna alternativa
    Given que el backend responde correctamente con una lista de rutas vacía
    When el conductor consulta el resultado
    Then WattWay muestra un estado vacío
    And no lo representa como un error de cálculo

  Scenario: La ruta supera la energía disponible para conservar la reserva
    Given que el consumo estimado excede la energía inicial menos la reserva
    When WattWay evalúa la alternativa
    Then informa el déficit energético
    And no indica que se cumple la reserva
```

### Búsqueda cercana y mapa integrado

```gherkin
Feature: Búsqueda de carga cercana

  Scenario: Permiso de ubicación denegado
    Given que el conductor deniega el permiso de ubicación
    When solicita buscar establecimientos cercanos
    Then WattWay informa que necesita la ubicación
    And no consulta el catálogo

  Scenario: El catálogo productivo está vacío
    Given que el catálogo de producción no contiene estaciones
    When una búsqueda cercana termina correctamente
    Then WattWay muestra que no encontró establecimientos
    And no presenta candidatos de investigación como estaciones reales

  Scenario: Candidato sin coordenadas
    Given un resultado de catálogo válido sin coordenadas
    When WattWay presenta los resultados en el mapa integrado
    Then el resultado puede conservarse en la lista según la política de búsqueda
    And no se crea un marcador para ese candidato
```

### Comunidad — extensión futura

```gherkin
Feature: Reportes comunitarios de estaciones (no disponible en el MVP actual)

  Scenario: No existe autenticación y persistencia integradas
    Given que los endpoints comunitarios y la autenticación no están implementados
    When un usuario abre la sección Comunidad
    Then WattWay no presenta publicación o consulta de reportes como funcionalidad disponible

  Scenario: Un reporte aislado no constituye consenso
    Given un reporte aprobado reciente de un solo autor
    When se evalúa la política de dominio
    Then el reporte no se clasifica como consenso
    And no modifica la disponibilidad oficial del catálogo

  Scenario: Tres autores distintos alcanzan el umbral de dominio
    Given reportes recientes aprobados del mismo tipo de tres autores distintos
    When se evalúa la política de dominio
    Then el resultado puede indicar consenso comunitario
    And no se presenta como disponibilidad en tiempo real
```

Los escenarios comunitarios reflejan reglas unitarias existentes en el backend. No verifican persistencia, autenticación, HTTP ni una experiencia completa en Flutter.

## 11. Restricciones y dependencias externas

- **Google Routes API:** el backend hace la consulta de rutas; `GOOGLE_ROUTES_API_KEY` permanece en el servidor. La solicitud de cliente contiene solo consultas de texto. El backend usa conducción estándar y preferencia regional `EC`; las alternativas dependen del proveedor.
- **Configuración de backend:** Flutter requiere `WATTWAY_BACKEND_BASE_URL`. Sin esa configuración se usa un repositorio no configurado. Backend escucha por defecto en `127.0.0.1:8080`; para Web, CORS usa una lista explícita de orígenes.
- **Geolocalización:** depende de Geolocator y permisos del navegador/sistema. El flujo es de posición puntual.
- **Mapa:** depende de `flutter_map`, `latlong2` y un servidor de tiles. En debug se configura OpenStreetMap como fuente de desarrollo; release requiere URL y atribución de proveedor.
- **Catálogo:** Flutter lee el asset `assets/data/charging_stations.geojson` mediante `rootBundle`. El backend no lo consulta y no comparte las clases de Flutter.
- **Persistencia del perfil:** SharedPreferences local, sin cuenta ni sincronización remota.
- **Comunidad:** no hay persistencia, autenticación ni servicios HTTP comunitarios.
- **Pruebas:** existen pruebas unitarias, de widgets, de mappers/repositorios y backend usando fixtures, repositorios falsos y clientes simulados. Este documento no afirma que se hayan ejecutado durante su redacción.

## 12. Limitaciones conocidas

1. El GeoJSON de producción está vacío (`catalogVersion: 0.1.0`). Los 31 candidatos del inventario de investigación no son estaciones publicadas.
2. El parser actual requiere geometría Point y coordenadas para cada Feature; no admite registrar por este formato una estación todavía no georreferenciada.
3. No hay interfaz funcional independiente para catálogo/estaciones ni mapa general.
4. La búsqueda cercana no puede ofrecer resultados reales hasta publicar datos válidos y trazables.
5. La integración de rutas depende de una URL de backend y de la disponibilidad/configuración de Google Routes.
6. La validez de pruebas automatizadas presentes no implica que cada plataforma o proveedor externo se haya probado manualmente en producción.
7. Community tiene reglas y casos de uso, pero carece de autenticación, autorización, repositorio concreto, persistencia, catálogo de referencia del backend, endpoints y consumo desde Flutter.
8. El catálogo documenta una política de publicación basada en acceso público confirmado, mientras el modelo contempla `customersOnly` y `unknown`. La regla efectiva para producción debe aclararse.

## 13. Decisiones técnicas pendientes

Las siguientes decisiones no quedan resueltas por esta especificación:

1. **Acceso:** si el catálogo de producción admitirá estaciones `customersOnly` o con acceso `unknown`, y cómo se reflejará la política del README frente a la búsqueda de emergencia.
2. **Geometría ausente:** si el esquema GeoJSON se ampliará para admitir estaciones sin coordenadas verificadas.
3. **Identidad de conectores:** si el ID de reporte apunta a `ChargingPoint.id` o se requiere una identidad independiente para un conector físico. `StationConnector` actualmente no tiene ID propio.
4. **Mapa en producción:** proveedor de tiles, condiciones de uso, atribución y configuración de despliegue.
5. **Comunidad:** proveedor de autenticación, almacenamiento, estrategia de autorización, moderación, límites contra abuso y retención de datos.
6. **Sincronización del catálogo:** fuente canónica, empaquetado para backend y Flutter, versionado, hash, ciclo de actualización e IDs retirados.
7. **Rendimiento y disponibilidad:** objetivos cuantitativos para latencia, concurrencia y SLO.
8. **Publicación de reportes sobre infraestructura no confirmada:** determinar si se rechazará el reporte o se diseñará un flujo separado de verificación; en ningún caso debe convertirse automáticamente en estado oficial.

Estas decisiones deberán registrarse como cambios aprobados antes de convertir los requisitos pendientes en criterios de liberación.
