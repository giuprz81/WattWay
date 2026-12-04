# Seguridad de WattWay

## 1. Introducción y alcance

Este documento registra controles de seguridad observables en el código y la configuración inspeccionados de WattWay, junto con sus riesgos residuales y mejoras recomendadas. WattWay consta de una aplicación Flutter multiplataforma y un servicio independiente Dart/Shelf que consulta Google Routes API. La inspección no equivale a una prueba de penetración ni acredita cumplimiento normativo, certificación o ausencia de vulnerabilidades. No se conocen incidentes de seguridad a partir de los archivos revisados.

Las etiquetas distinguen el estado de cada afirmación: **Implementado** identifica un control visible en el código/configuración; **Parcial** indica cobertura limitada; **Pendiente** es una recomendación y no debe interpretarse como capacidad actual. Las rutas citadas facilitan la verificación.

## 2. Activos y datos que requieren protección

- **Clave de Google Routes (`GOOGLE_ROUTES_API_KEY`):** permite invocar un servicio externo y puede generar consumo o cargos si se abusa de ella.
- **Perfil del vehículo:** marca, modelo y características técnicas guardadas localmente. Puede revelar información sobre el vehículo de una persona.
- **Ubicación del dispositivo:** coordenadas obtenidas para la búsqueda cercana. Su exposición puede revelar la posición del conductor.
- **Consultas de origen y destino y respuestas de rutas:** pueden revelar desplazamientos. La consulta viaja al backend WattWay y este la reenvía a Google Routes.
- **Catálogo de estaciones:** integridad de los registros, coordenadas, conectores, acceso y procedencia. El GeoJSON de producción inspeccionado está vacío; el inventario de investigación no es una fuente publicada por la aplicación.
- **Integridad de la aplicación, el backend y sus dependencias:** una modificación maliciosa podría alterar rutas, mostrar datos engañosos o exponer información.
- **Credenciales y entorno de desarrollo:** secretos locales, configuración de despliegue y credenciales externas que pudieran existir fuera del repositorio inspeccionado.

## 3. Amenazas, controles y riesgo residual

| Activo | Amenaza e impacto posible | Control observado | Riesgo residual o medida pendiente |
|---|---|---|---|
| Clave de Google | Exposición en el cliente o repositorio, con uso no autorizado y consumo de cuota. | La integración de Google está en el backend; el cliente usa `WATTWAY_BACKEND_BASE_URL`. El adaptador agrega la clave en una cabecera saliente y no la incluye en la respuesta pública ni en los mensajes de inicio inspeccionados. `.gitignore` excluye `.env` y `.env.*`, y permite `.env.example`. | No se puede demostrar con una inspección puntual que ningún secreto haya estado en el historial, artefactos, copias o sistemas externos. No se observó evidencia de Secret Manager, rotación automatizada ni restricciones de clave. Aplicar gestión de secretos y revisar historial y configuración de despliegue antes de publicar. |
| Endpoint de rutas | Solicitudes grandes, malformadas o con campos inesperados pueden consumir recursos o provocar errores. | El handler limita el cuerpo a 16 KiB, exige JSON y valida estructura, tipos, campos permitidos y consultas no vacías. La respuesta de Google se valida antes de convertirse al contrato WattWay. | El límite de cuerpo no limita frecuencia ni costo total. Mantener pruebas de límites y añadir controles de tasa y cuotas en el perímetro. |
| Servicio/backend | Abuso automatizado del endpoint puede consumir cuota de Google o degradar el servicio. | Timeout de 15 s hacia Google; respuestas del proveedor se traducen a errores públicos controlados. | **No se observó autenticación, rate limiting entrante ni cuotas por cliente.** CORS no mitiga llamadas desde clientes no navegador. El despliegue público requiere controles de abuso, cuotas y monitoreo antes de abrir el endpoint. |
| API y recursos | Acceso no autorizado a funciones o datos. | La API expone únicamente salud y planificación de rutas según el código revisado; no hay persistencia de usuarios ni funciones privadas que se hayan observado. | No hay autenticación ni autorización. Si se agregan datos personales o funciones de escritura, definir identidad, autorización y controles por recurso antes de exponerlas. |
| Catálogo GeoJSON | Manipulación, corrupción o publicación de registros sin respaldo podría producir recomendaciones engañosas. | El repositorio implementa validaciones de esquema y filtros relacionados con el acceso público confirmado. El catálogo productivo está vacío y su comportamiento todavía no se ha validado con un conjunto real de estaciones publicadas. | No hay catálogo de producción disponible que permita validar contenido operacional. La integridad del asset y el proceso de aprobación/publicación siguen siendo responsabilidad de desarrollo y despliegue; el inventario de investigación no debe copiarse como si fuera producción. |
| Ubicación, perfil y consultas | Exposición accidental mediante almacenamiento, telemetría, logs o respuestas. | El perfil permanece en almacenamiento local mediante SharedPreferences; la búsqueda cercana usa la ubicación con el catálogo local. Para planificar, Flutter envía consultas de texto, pero no envía el perfil, el porcentaje de batería ni el consumo. No se observó middleware de logging de solicitudes en el backend. | No se implementa ni se pudo confirmar cifrado de los datos locales. Las consultas de origen/destino sí llegan a WattWay y Google; el proveedor de tiles recibe solicitudes de mapa desde el cliente. No se inspeccionaron políticas de retención de proveedores externos ni despliegues. |
| Dependencias de terceros | Vulnerabilidad en paquetes o compromiso de cadena de suministro. | Los manifiestos y archivos de bloqueo declaran versiones de dependencias. | No se encontró una configuración de CI o análisis automático de vulnerabilidades en las ubicaciones inspeccionadas. La existencia de un lockfile no demuestra que las versiones hayan sido auditadas. Incorporar revisión periódica de avisos y actualización controlada. |
| Código producido con IA/agentes | Código inseguro, secretos incluidos en prompts o cambios aceptados sin revisión. | En esta sesión se utiliza Codex para asistencia. El repositorio inspeccionado no muestra configuración de MCP integrada ni una política automatizada de agentes. | No puede inferirse el uso global de agentes por el equipo ni revisarse la configuración global de la estación de trabajo. Revisar manualmente cambios generados, no proporcionar secretos a herramientas, y ejecutar análisis y pruebas antes de aceptar cambios. |

Los controles anteriores reducen riesgos específicos, pero no constituyen una garantía de seguridad del sistema completo.

## 4. Secretos y configuración sensible

### Clave de Google Routes

**Implementado:** `backend/.env.example` documenta `GOOGLE_ROUTES_API_KEY` sin valor. `BackendConfig` la obtiene del entorno; el arranque permite ejecutar el servidor sin ella, y la consulta de rutas falla con un error público de servicio no disponible. El adaptador `GoogleRoutesProvider` la utiliza únicamente en la comunicación saliente con Google. La clave no forma parte del contrato Flutter ni debe incluirse en una compilación cliente. Referencias: `backend/lib/src/config/backend_config.dart`, `backend/bin/server.dart` y `backend/lib/src/infrastructure/google_routes_provider.dart`.

El `.gitignore` raíz excluye `.env` y `.env.*` y conserva `.env.example`. Esto es una prevención para archivos locales ignorados; no elimina secretos que ya se hayan comprometido, copiado o incluido en otros artefactos. En los archivos de configuración revisados, `.env.example` contiene una referencia vacía a la variable y no una clave real. No se ejecutó una búsqueda exhaustiva de secretos ni se verificaron el historial Git, artefactos publicados, variables del proveedor de despliegue u otros sistemas externos.

**Pendiente:** inyectar la clave desde el mecanismo de secretos del entorno de despliegue, restringirla al servicio/API y cuotas necesarias cuando el proveedor lo permita, establecer rotación y evitar que los valores de entorno se impriman o adjunten a diagnósticos.

### URL del backend

Flutter selecciona el repositorio HTTP cuando recibe `WATTWAY_BACKEND_BASE_URL`; esta configuración no es una credencial y puede quedar visible en la aplicación. El cliente acepta URL HTTP o HTTPS según su validación actual. Para producción debe apuntar a un endpoint HTTPS administrado; no se observó una exigencia de HTTPS en el cliente. Referencias: `lib/app/app_dependencies.dart` y `lib/data/datasources/http_route_data_source.dart`.

## 5. Validación de entradas y errores

**Controles observados en el backend:**

- Cuerpo máximo de solicitud: **16 KiB**.
- Se exige `Content-Type` JSON y un objeto con `origin` y `destination`; cada ubicación debe incluir una consulta de texto no vacía. Campos adicionales o estructuras/tipos inesperados se rechazan.
- Solicitudes inválidas producen `400 REQUEST_INVALID`. El handler también limita el método y las rutas que atiende.
- El resultado del proveedor se valida: IDs, distancia entera no negativa y duración convertible y no negativa. Las respuestas JSON inválidas o con métricas inválidas se convierten a error controlado.
- Los errores públicos usan un envoltorio uniforme con `requestId` y datos semánticos; no incluyen la excepción interna ni la clave. La configuración inválida detiene el arranque con un mensaje genérico; una clave ausente se comunica como indisponibilidad del servicio.
- El adaptador aplica timeout de 15 segundos. Los estados del proveedor se traducen a códigos públicos como `ROUTE_SERVICE_TIMEOUT`, `ROUTE_SERVICE_UNAVAILABLE`, `ROUTE_SERVICE_INVALID_RESPONSE` y `INTERNAL_ERROR` según el caso.

El contrato exacto de errores y estados se describe en [`api.md`](api.md) y se implementa en `backend/lib/src/http/`. El backend no clasifica de forma concluyente una respuesta vacía de Google como ubicación inexistente o ambigua; una lista de rutas vacía es válida.

**Controles Flutter observados:** la pantalla y Domain validan datos de vehículo y porcentajes antes de calcular. `BackendRouteRepository` transforma los errores de API en estados semánticos y la interfaz presenta mensajes sanitizados, sin mostrar cuerpos internos del servidor. La validación del cliente mejora la experiencia, pero no sustituye validación en el backend.

## 6. Red, CORS y exposición de API

- **Host/puerto:** `backend/.env.example` muestra `HOST=127.0.0.1` y `PORT=8080` como configuración local. La aplicación lee ambos desde el entorno. Un despliegue puede configurar otros valores; no se verificó un despliegue activo.
- **Transporte:** Shelf sirve HTTP. No se observó terminación TLS dentro del servicio; HTTPS debe proporcionarse mediante el entorno de despliegue o proxy frontal antes de transmitir consultas por redes no confiables.
- **CORS:** hay una lista explícita `ALLOWED_WEB_ORIGINS`, con validación de origen y rechazo de comodín. Esto reduce qué páginas de navegador pueden leer respuestas mediante CORS cuando la política está configurada. La lista de desarrollo debe contener el origen exacto de Flutter Web, incluyendo puerto. `GET /health` se procesa antes del middleware CORS de rutas.
- **Autenticación y autorización:** no se observaron. El endpoint de rutas no requiere identidad.
- **Límites de abuso:** hay límite de tamaño y timeout externo, pero no limitador de tasa entrante ni cuota por usuario/IP implementados en el backend inspeccionado.

CORS es una política aplicada por navegadores para controlar acceso de páginas a respuestas; **no autentica** al solicitante ni impide que scripts, aplicaciones nativas o llamadas directas accedan al endpoint. Por tanto, una allowlist CORS no protege por sí sola la cuota de Google ni hace privada una API pública.

## 7. Privacidad, almacenamiento y permisos

### Perfil y consultas

El perfil se serializa y persiste localmente con SharedPreferences bajo una clave versionada. No se observó cuenta, sincronización entre dispositivos ni cifrado adicional implementado por WattWay. El comportamiento de protección física depende de la plataforma y del almacenamiento que provea el paquete; no debe afirmarse que el perfil está cifrado en reposo.

En una planificación, Flutter envía al backend los textos de origen y destino. El backend transforma las consultas en direcciones para Google Routes. El perfil, la capacidad/consumo, la batería inicial y la reserva se mantienen en Flutter para el cálculo energético local y no se incluyen en la solicitud HTTP actual. Las búsquedas cercanas consultan el catálogo local y no requieren enviar la ubicación al backend de rutas.

### Geolocalización

En el flujo de búsqueda cercana inspeccionado, la implementación solicita una ubicación puntual mediante Geolocator. No se observó allí persistencia de un historial de coordenadas, seguimiento continuo ni ubicación en segundo plano. Los permisos y el diálogo dependen del navegador o del sistema operativo. El código traduce estados de permisos, servicio y timeout a errores de aplicación. No se verificó la configuración de permisos en todos los dispositivos o políticas de navegador; la disponibilidad real debe probarse en las plataformas de distribución.

### Mapa y servicios de tiles

El mapa integrado usa `flutter_map` y `latlong2`. La configuración observada contempla tiles públicos de OpenStreetMap en depuración y permite configurar una URL de tiles y atribución en release. Al solicitar tiles, el proveedor recibe al menos la conexión de red del cliente y las coordenadas de los tiles solicitados; no se observó un proxy WattWay para esas solicitudes. No hay proveedor de tiles de producción seleccionado en el código inspeccionado. Deben revisarse atribución, términos de uso, disponibilidad y privacidad del proveedor elegido antes de publicar.

## 8. Terceros y cadena de suministro

| Componente | Uso observado | Consideración de seguridad |
|---|---|---|
| Google Routes API | El backend solicita alternativas de conducción y reenvía consultas de origen/destino. | Clave solo en servidor; revisar cuotas, restricciones, permisos y condiciones de tratamiento de consultas. No se verificó la configuración real del proyecto Google. |
| `http` (Flutter y backend) | Comunicación HTTP del cliente y solicitudes salientes del backend. | Mantener versiones actualizadas; no desactivar validaciones TLS ni incorporar secretos en registros. |
| Shelf | Servidor HTTP y composición de middleware/rutas. | Expuesto a Internet requiere TLS perimetral, control de abuso, monitoreo y despliegue seguro. |
| `geolocator` | Obtención puntual de ubicación en plataformas admitidas. | Solicitar solo cuando la función lo necesita; explicar y probar los permisos en cada plataforma. |
| `shared_preferences` | Persistencia local del perfil. | No asumir cifrado o almacenamiento apto para secretos. |
| `flutter_map` / `latlong2` | Presentación y coordenadas del mapa. | Las solicitudes de mosaicos contactan un proveedor externo. Confirmar proveedor, atribución y condiciones para release. |

Los manifiestos relevantes son `pubspec.yaml` y `backend/pubspec.yaml`; existen archivos de bloqueo. No se encontró evidencia, en la configuración inspeccionada, de escaneo automatizado de CVE, política de actualización obligatoria o CI que impida dependencias vulnerables. La mera declaración de paquetes no permite concluir que estén libres de vulnerabilidades.

## 9. Uso de IA, agentes y MCP

La preparación de este documento se realiza con asistencia de Codex. Esto describe únicamente esta interacción y no permite afirmar que el equipo use agentes en todas las tareas ni que WattWay integre capacidades de IA en ejecución.

En los archivos del repositorio inspeccionados no se identificó servidor MCP, dependencia MCP, endpoint para agentes ni configuración de permisos de agentes. No se inspeccionaron configuraciones globales de la máquina o servicios externos del usuario. Por ello no es posible afirmar qué herramientas externas tienen acceso al entorno de desarrollo.

Riesgos a considerar en el proceso: inclusión accidental de secretos o datos personales en prompts; aceptación de código generado sin revisión; instrucciones maliciosas dentro de contenido externo; y cambios que evadan validación. Medidas recomendadas, no controles acreditados por el código: no proporcionar claves ni datos reales a herramientas, revisar diferencias y dependencias propuestas por agentes, validar cambios con pruebas/análisis y requerir aprobación humana para cambios de seguridad o despliegue. No se encontró una política de agentes o flujo obligatorio de revisión automatizada en los archivos de configuración inspeccionados.

## 10. Mejoras priorizadas

Las siguientes acciones son recomendaciones; no forman parte de los controles ya implementados.

### Alta prioridad — antes de exponer el backend públicamente

1. Colocar HTTPS delante del backend y comprobar que el endpoint de producción no acepte tráfico HTTP no cifrado.
2. Incorporar limitación de tasa, cuotas y protección contra automatización/abuso para evitar consumo descontrolado de Google Routes; decidir si el producto requiere autenticación o algún mecanismo equivalente.
3. Gestionar `GOOGLE_ROUTES_API_KEY` mediante Secret Manager o equivalente, restringirla, rotarla y comprobar que no aparece en repositorios, artefactos o logs, incluida una revisión de historial apropiada.
4. Configurar y probar una allowlist CORS de producción con orígenes exactos. Mantener claro que es defensa de navegador, no control de acceso.
5. Definir métricas y alertas de errores, cuota, latencia y abuso sin registrar consultas completas ni secretos por defecto.

### Prioridad media

1. Definir retención y minimización para consultas de ruta, logs del proxy, diagnósticos y datos de terceros.
2. Revisar periódicamente dependencias y avisos de seguridad; añadir análisis automatizado en CI si se establece ese proceso.
3. Documentar permisos de ubicación y comportamiento de almacenamiento para Windows y Web, y verificarlo en los builds de distribución.
4. Establecer control de cambios y aprobación para el GeoJSON; separar de forma operativa el inventario de investigación del catálogo publicado.

### Prioridad baja — gobierno del proceso

1. Formalizar pautas de uso de Codex/agentes/MCP, si el equipo decide adoptarlos: límites de acceso, manejo de secretos, revisión humana y registro de cambios.
2. Añadir una revisión periódica de esta evaluación y de los proveedores externos antes de cada release relevante.

## 11. Aspectos no verificables con esta inspección

- Si alguna clave o credencial se expuso históricamente, está en artefactos, ramas remotas, registros de CI o gestores de despliegue. No se examinó historial Git ni se ejecutó un escáner de secretos.
- Si el backend está desplegado, quién puede alcanzarlo, qué proxy termina TLS, qué firewall/reglas de red operan o si el entorno aplica rate limiting.
- Restricciones, cuotas, facturación, rotación y permisos configurados en Google Cloud.
- Cifrado de almacenamiento proporcionado por cada plataforma para SharedPreferences, políticas de respaldo del dispositivo y permisos reales de cada instalación.
- Proveedor final de tiles en release y sus prácticas de retención.
- Configuraciones globales de MCP/agentes, herramientas conectadas o políticas institucionales fuera del repositorio.
- Estado de vulnerabilidades actual de cada dependencia; no se consultaron bases externas ni se ejecutaron análisis.

Las afirmaciones de este documento se limitan al árbol de código y configuración disponible. Para afirmar controles de producción se requiere verificar también la infraestructura desplegada y sus políticas.
