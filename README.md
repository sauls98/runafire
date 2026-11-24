# Runa Fire

Aplicación móvil Flutter de la comunidad **Runa Fire** (paquete `sportflix`): agenda de encuentros, ficha de cada evento con programa y recordatorios, y fototeca con visor a pantalla completa. La app funciona sin conexión con el contenido incluido y puede actualizarse desde una URL remota.

El repositorio nació como *OneSport*; el código antiguo (`lib/Modules/`, `lib/laoyt/`, `lib/shared/`, `lib/Modle/`, …) sigue en el proyecto pero **no** forma parte de la app activa. La entrada actual es `lib/main.dart` → `lib/runa/`.

## Funciones

- **Inicio** — próximo encuentro con cuenta atrás, estadísticas, accesos directos y texto del proyecto.
- **Proyecto** — presentación, pasos de uso y próximos encuentros.
- **Agenda** — todos / próximos / pasados, filtro "solo favoritos", agrupado por mes, estado HOY/FINALIZADO.
- **Detalle del evento** — fecha, hora, sede con apertura de mapa, programa por horas, copiar detalles, añadir al calendario (Google Calendar) y recordatorio local.
- **Fototeca** — álbumes con portada, pestaña de **fotos favoritas**, cuadrícula por álbum y visor a pantalla completa con deslizar, zoom y favoritos.
- **Favoritos persistentes** — eventos y fotos guardados con `shared_preferences`.
- **Recordatorios** — notificación local a las 09:00 del día anterior (o 1 h antes si el evento está muy cerca) con `flutter_local_notifications`.
- **Datos** — JSON incluido + caché en el dispositivo + recarga remota opcional y *pull to refresh* en cada pestaña.

## Estructura

```
lib/main.dart                  Entrada: RunaFire + RunaScope + MaterialApp
lib/runa/theme.dart            Paleta y tema (oscuro, ámbar #ffa726)
lib/runa/dates.dart            Fechas/horas en español y cuenta atrás
lib/runa/models.dart           Content / EventItem / Album / Photo tolerantes a datos incompletos
lib/runa/content_repository.dart  Carga remota, JSON incluido y caché
lib/runa/favorites_store.dart  Favoritos persistentes
lib/runa/reminders.dart        Notificaciones locales programadas
lib/runa/app_state.dart        Estado de la app, favoritos y recordatorios
lib/runa/ui/                   Pantallas y componentes compartidos
as/runa_fire.json              Contenido por defecto
```

## Editar el contenido

El contenido vive en `as/runa_fire.json`. Los campos son tolerantes: si falta `programa`, `fotos` o incluso `eventos`, la app muestra un estado vacío en lugar de fallar.

```json
{
  "introduccion": "Texto de portada",
  "proyecto": "Texto de la pestaña Proyecto",
  "eventos": [
    {
      "nombre": "Runa Fire · Encuentro de diciembre",
      "fecha": "2026-12-12",
      "hora": "15:00",
      "lugar": "Parque de la Exposición, Lima",
      "descripcion": "Descripción del encuentro",
      "programa": [
        { "hora": "15:00", "actividad": "Acreditación y bienvenida" }
      ]
    }
  ],
  "albumes": [
    {
      "nombre": "Aniversario de la comunidad",
      "fotos": [
        { "archivo": "assaets/paisaje.webp", "descripcion": "La sede lista" }
      ]
    }
  ]
}
```

Formatos de fecha aceptados: `2026-12-12`, `12/12/2026`, `12 de diciembre de 2026`, `diciembre 12, 2026`. Las horas aceptan `15:00`, `15.30`, `3:00 pm`. Las fotos usan rutas de assets (la carpeta del proyecto se llama `assaets/`, con esa grafía).

Los eventos y álbumes de ejemplo usan fotos existentes del proyecto: sustitúyelos por el contenido real antes de publicar.

## Contenido remoto

Sin configuración, la app usa `as/runa_fire.json` y lo guarda en caché. Para actualizar desde una URL:

```sh
flutter run --dart-define=RUNA_CONTENT_URL=https://ejemplo.com/runa_fire.json
```

Si la descarga falla o el JSON no es válido, se mantiene el último contenido guardado en el dispositivo; solo si no hay caché se usa el JSON incluido en la app. La fuente activa se muestra al pie de Inicio ("Actualizado desde la nube", "Guardado en el dispositivo" o "Contenido incluido en la app").

## Notificaciones

- Android: `POST_NOTIFICATIONS` y `RECEIVE_BOOT_COMPLETED` declarados en `android/app/src/main/AndroidManifest.xml`, con los receptores de `flutter_local_notifications`.
- `android/app/build.gradle` tiene `coreLibraryDesugaringEnabled true` y `desugar_jdk_libs:2.0.4`, necesarios para las notificaciones programadas.
- El permiso se solicita la primera vez que se activa un recordatorio. Si el usuario lo deniega, la app lo explica con un aviso.
- Los avisos son inexactos (`inexactAllowWhileIdle`) para no requerir el permiso de alarmas exactas.

## Ejecutar y probar

Con el lanzador local de este workspace (Flutter 3.22.3, Java 17, API 34):

```powershell
.\flutter-local.cmd pub get
.\flutter-local.cmd analyze lib\runa lib\main.dart test
.\flutter-local.cmd test --no-pub
.\flutter-local.cmd build apk --debug --no-pub
```

Pruebas incluidas:

- `test/content_test.dart` — fechas, horas, parseo tolerante, orden y recordatorios.
- `test/store_test.dart` — favoritos persistentes, contenido remoto y respaldo offline.
- `test/app_smoke_test.dart` — arranque real de la app, navegación por pestañas y álbum → visor.

`test/runa_app_test.dart.disabled` es una prueba antigua de un intento anterior que hace referencia a pantallas que ya no existen; está desactivada con la extensión `.disabled` y puede eliminarse cuando se decida.

> `flutter analyze` sobre todo el proyecto sigue mostrando avisos del código heredado de OneSport; `lib/runa` y `lib/main.dart` están limpios.

### Si el build de Android falla en `compileFlutterBuildDebug`

Si Gradle termina con `Cannot invoke "java.io.File.exists()" because "parent" is null`, hay artefactos de compilación de otra máquina (rutas `W:\…`) en `build/` y `.dart_tool/flutter_build/`. Borra esas dos carpetas y vuelve a compilar; no se pierde código ni configuración:

```powershell
Remove-Item -Recurse -Force build, .dart_tool\flutter_build
.\flutter-local.cmd build apk --debug --no-pub
```

## Windows setup in this workspace

Flutter 3.22.3, Dart, Java 17, Android API 34, and Gradle are available under `.tools/`. Use the local launcher so the required paths and writable caches are configured:

```powershell
.\flutter-local.cmd test --no-pub
.\flutter-local.cmd run -d emulator-5554 --no-pub
```

The emulator must be running in Android Studio. `abrir-android-studio.cmd` opens Studio with project-local settings and the downloaded Dart and Flutter plugins. If Studio asks for a Flutter SDK, select `.tools/flutter-3.22.3` in this directory.

Los targets de escritorio están desactivados en la configuración local del proyecto (`.tools/user-config`) porque Windows sin Modo Desarrollador no permite crear los symlinks de plugins; la app es móvil.

`android/local.properties` contiene las rutas del SDK de esta máquina y está ignorado por Git. `.tools/` contiene herramientas y cachés instaladas y también está ignorado.

## Configuration and security

Firebase client configuration is public application metadata; it does not grant server-side privileges by itself. Protect project data with Firebase Authentication, restrictive Firestore Security Rules, and API-key restrictions. Keep service-account files, signing credentials, and server tokens out of source control. Review the Firestore and API rules for every collection and stream endpoint before release.

The repository contains an API-style Firebase client key in application source and Firebase client configuration. Client keys are visible in distributed apps, but their Google API restrictions and Firebase rules should be reviewed. Rotate or restrict credentials if they grant broader access than intended.

## Scope and release checks

La app activa no depende de Firebase: el contenido remoto es un JSON por HTTPS. Verifica la disponibilidad del endpoint, los derechos de las imágenes y el `applicationId` (`com.example.sportflix`) antes de publicar. Las notificaciones programadas y la apertura de mapa/calendario requieren verificación en un dispositivo real; un build correcto no demuestra entrega de notificaciones.
