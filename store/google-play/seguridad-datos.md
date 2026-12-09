# Formulario "Seguridad de los datos" — respuestas sugeridas

Basadas en cómo funciona la app hoy. **Revísalas antes de enviar**: son tu declaración ante Google.

## Preguntas generales
- ¿Recopila o comparte la app algún tipo de dato de usuario obligatorio? **Sí** (ubicación, solo al usar el planificador de viajes).
- ¿Todos los datos se cifran en tránsito? **Sí** (todas las conexiones son HTTPS).
- ¿Ofreces una forma de solicitar la eliminación de datos? **No aplica**: no se guardan datos personales en servidores propios.

## Tipos de datos
| Categoría | Tipo | ¿Se recopila? | Finalidad | ¿Opcional? |
|---|---|---|---|---|
| Ubicación | Ubicación precisa | **Sí**: las coordenadas de origen y destino se envían a OpenRouteService al usar el planificador (si el origen es tu ubicación actual) | Funcionalidad de la app | **Sí** (el planificador es opcional) |
| Ubicación | Ubicación aproximada | No | — | — |
| Información personal | Nombre, correo, dirección, teléfono, etc. | No | — | — |
| Información financiera | Cualquiera | No | — | — |
| Salud y estado físico | Cualquiera | No | — | — |
| Mensajes, fotos, archivos, contactos, calendario | Cualquiera | No | — | — |
| Actividad en la app / búsquedas / navegación web | Cualquiera | No | — | — |
| Información del dispositivo o identificadores | ID de publicidad, ID de dispositivo | No | — | — |
| Fallos y diagnósticos | Cualquiera | No | — | — |

Notas:
- La ubicación para mostrar las gasolineras cercanas se procesa **solo en el dispositivo** y no se envía a ningún sitio.
- El servicio de rutas (OpenRouteService) actúa como proveedor de servicio que procesa la petición; si Google te pide marcarlo como "compartido", responde según su ayuda vigente sobre proveedores de servicios.
- Si en el futuro añades analítica, anuncios o un servidor propio, hay que actualizar este formulario y la política.

## Permisos declarados en la app
- `INTERNET`
- `ACCESS_FINE_LOCATION` y `ACCESS_COARSE_LOCATION` (solo primer plano)
