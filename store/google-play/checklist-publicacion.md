# Checklist de publicación — Google Play

## Archivos de este paquete
| Archivo | Para qué |
|---|---|
| `gasolineras-cerca-1.0.1+4.aab` | Paquete de la app firmado, para subir a Google Play |
| `ficha-tienda.md` | Textos de la ficha y declaraciones |
| `politica-privacidad.md` | Borrador de política de privacidad (hay que publicarla en una URL) |
| `seguridad-datos.md` | Respuestas del formulario de seguridad de datos |
| `icono-512.png`, `imagen-cabecera-1024x500.png`, `capturas/` | Gráficos de la ficha |

## Antes de subir (lo haces tú)
1. [ ] Crear cuenta en **Google Play Console** (pago único ~25 USD) y completar la verificación de identidad.
2. [ ] Rellenar los huecos `[ ... ]` de la política (titular, correo, fecha) y **publicarla en una URL pública**.
3. [ ] Poner correo de soporte y URL de la política en la ficha.

## En la consola
1. [ ] Crear la app → idioma Español, tipo "App", gratuita.
2. [ ] Activar **Play App Signing** (te lo ofrece al subir el primer `.aab`; tu clave actual actúa como clave de subida).
3. [ ] Subir primero el `.aab` a una **prueba interna** y probarla en un móvil real.
4. [ ] Completar: ficha de la tienda, gráficos, política de privacidad, formulario de seguridad de datos, clasificación de contenido, público objetivo, declaración de anuncios.
5. [ ] Si tu cuenta es **personal y nueva**, Google suele exigir una **prueba cerrada** con testers durante unos 14 días antes de publicar en producción (comprueba los requisitos vigentes). Las cuentas de organización suelen estar exentas.
6. [ ] Enviar a revisión (producción).

## Clave de firma — IMPORTANTE
- Archivo de la clave: `android/app/upload-keystore.jks`
- Contraseñas y alias: `android/key.properties`
- **Haz copia de seguridad de ambos archivos en un lugar seguro y privado.** No los subas a repositorios ni los compartas.
- Si pierdes la clave de subida, Google permite solicitar un restablecimiento (mientras uses Play App Signing), pero es un proceso lento.

## Para sacar actualizaciones
1. Sube la versión en `pubspec.yaml` (`version: 1.0.0+1` → `1.0.1+2`; el número tras el `+` debe aumentar en cada subida).
2. Genera el paquete: `flutter build appbundle --release`
3. Sube `build/app/outputs/bundle/release/app-release.aab`.

## Pendiente técnico antes de tener muchos usuarios
- **Rutas:** el planificador usa OpenRouteService (plan gratuito, ~2000 peticiones/día; confírmalo en su panel). Rellena `Secrets.ors` en `lib/data/secrets.dart`.
- **Mapa:** usa MapTiler (plan gratuito, uso no comercial y con límite mensual). Rellena `Secrets.maptiler`.
- **Búsqueda de lugares:** usa el servicio público Photon (Komoot), de uso razonable.
- **Claves:** `lib/data/secrets.dart` está en `.gitignore`; no lo subas.
