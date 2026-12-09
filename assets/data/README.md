# Catálogo GeoJSON de estaciones

`charging_stations.geojson` es el catálogo local versionado de WattWay. El
archivo de producción empieza deliberadamente vacío hasta que haya registros
reales con fuente, licencia o condiciones de uso y acceso público confirmado.
Los fixtures sintéticos pertenecen exclusivamente a `test/`.

## Estructura

El documento debe ser un GeoJSON `FeatureCollection` con los miembros adicionales
`schemaVersion` y `catalogVersion`. La versión de esquema admitida actualmente es
`1.0.0`; cada versión de catálogo debe cambiar cuando se actualice su contenido.

Cada elemento de `features` debe ser un `Feature` con:

- `id`: identificador interno de estación, único dentro del catálogo.
- `geometry`: `Point` con coordenadas 2D `[longitud, latitud]` en grados WGS84.
- `properties.countryCode`: código de país de dos letras.
- `properties.sources`: lista no vacía. Cada fuente requiere `sourceName` e
  `importedAt` en ISO-8601; `externalId`, `url`, `licenseReference`,
  `sourceUpdatedAt`, `lastVerifiedAt` y `verificationStatus` son opcionales.
- `properties.publicAccessConfirmed`: booleano opcional para poder representar
  acceso desconocido. Solo `true` permite publicar la estación; `false`, `null` o
  la ausencia del campo se excluyen. Un valor de otro tipo invalida el catálogo.
  La presencia de un registro verificado no demuestra por sí sola acceso público
  ni disponibilidad operativa.
- Campos opcionales de estación: `name`, `operatorName`, `address`, `city`,
  `province`, `openingHours`, `accessConditions` y `additionalDetails`.
- `chargingPoints`: puntos físicos solo cuando la fuente los identifica. Cada
  punto tiene `id`, `sourceId` opcional y `connectors` opcional o nulo.
- `connectorSummaries`: cantidades agregadas, separadas de puntos físicos. Los
  conectores pueden incluir `type` (nombre de `ConnectorType`), `sourceTypeLabel`
  original, `maxPowerKw` y `quantity`.
- `connectorInformationCompleteness`: `unknown`, `partial` o `complete`.
- `verificationStatus` y `lastVerifiedAt` describen la verificación del registro,
  no el estado en vivo del cargador.

No se incluyen datos de disponibilidad en tiempo real en esta fase. No se deben
calcular ni inventar puntos individuales a partir de cantidades agregadas.

## Publicar una actualización

Antes de añadir una estación, verifica la identidad y coordenadas, documenta la
fuente y sus condiciones de reutilización, confirma explícitamente el acceso
público y conserva la fecha declarada por la fuente y la fecha de importación.
No incluyas registros privados, restringidos o de acceso desconocido. Mantén los
conectores no normalizados en `sourceTypeLabel`; no los conviertas en un tipo
conocido por aproximación. Revisa el GeoJSON y actualiza `catalogVersion` en el
mismo cambio.
