# Propuesta ejecutiva de WattWay

## Problema

Planificar un desplazamiento en un vehículo eléctrico requiere más que conocer la distancia y el tiempo de viaje. El conductor también necesita estimar cuánta energía consumirá el recorrido, qué nivel de batería podría conservar al llegar y cómo respetar una reserva mínima. Cuando considera una recarga, debe poder identificar puntos cuyos conectores sean compatibles y cuya información tenga una fuente confiable. En Ecuador, WattWay aborda esta necesidad sin asumir que exista cobertura verificada de electrolineras en todas las zonas.

## Usuarios objetivo

WattWay está dirigido principalmente a conductores de vehículos eléctricos en Ecuador que desean preparar trayectos y evaluar su autonomía con los datos de su propio vehículo. Necesitan registrar capacidad útil, consumo promedio y conectores; indicar origen, destino y condiciones iniciales de batería; y consultar opciones de carga cercanas cuando haya registros aprobados disponibles.

## Solución propuesta

WattWay combina un planificador de rutas con una estimación energética personalizada. El usuario guarda localmente el perfil de su vehículo, solicita alternativas entre un origen y un destino y define el porcentaje inicial de batería y la reserva mínima de llegada. Para cada alternativa recibida, la aplicación estima energía requerida y batería al llegar usando su distancia y el consumo promedio configurado; compara las rutas por duración, consumo estimado y un criterio equilibrado.

Como función complementaria, el conductor puede solicitar una búsqueda cercana utilizando la ubicación puntual del dispositivo y los conectores de su perfil. Cuando el catálogo contiene registros confiables, los resultados pueden mostrarse en una lista o en el mapa integrado. La compatibilidad, el acceso y la verificación de infraestructura se presentan según la evidencia disponible, sin inferir disponibilidad operativa en tiempo real.

## Alcance del MVP

- Registrar, consultar y editar un perfil de vehículo, conservado localmente en el dispositivo.
- Ingresar origen y destino, batería inicial y reserva mínima.
- Consultar rutas mediante el backend WattWay cuando su dirección y el proveedor estén configurados.
- Mostrar las alternativas efectivamente recibidas y estimar localmente el consumo, la batería aproximada al llegar y el cumplimiento de la reserva.
- Comparar alternativas por duración, consumo estimado y criterio equilibrado.
- Buscar puntos de carga cercanos compatibles y presentarlos en lista y mapa integrado cuando existan registros aprobados en el catálogo.

El MVP no incluye navegación paso a paso, inserción automática de paradas de carga, reservas, pagos, estimaciones por elevación, regeneración o tráfico energético, disponibilidad en tiempo real ni reportes comunitarios de usuarios.

## Valor diferencial y estado actual

El valor de WattWay está en relacionar tres elementos que suelen consultarse por separado: la ruta recibida, las características energéticas del vehículo y, cuando hay evidencia suficiente, la búsqueda de puntos de carga compatibles. Así, el conductor puede interpretar las alternativas con una estimación ajustada a su perfil, sin presentarla como una predicción exacta del consumo real.

Esta propuesta describe el alcance del MVP, no afirma que todas sus capacidades estén disponibles hoy. El perfil y el flujo de planificación están implementados; la consulta de rutas depende de la configuración del backend y del proveedor. La búsqueda cercana y su mapa integrado tienen lógica implementada, pero el catálogo de producción está vacío, por lo que no se afirma cobertura real de estaciones. El alcance y las limitaciones se detallan en [`spec/spec.md`](../spec/spec.md) y [`docs/arquitectura.md`](arquitectura.md).
