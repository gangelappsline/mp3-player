# Sonata — reproductor local Android

Aplicación Flutter organizada por features para reproducir música local. La base está enfocada en Android y deja separadas las dependencias de plataforma para seguir creciendo hacia una versión de producción.

> **Estado real del entregable:** es un MVP ejecutable con escaneo MediaStore, caché local, permiso de audio, reproducción en segundo plano con MediaSession, biblioteca/búsqueda, navegación, cola, favoritos, playlists locales básicas, ecualizador de UI y preferencias. No afirmamos que todos los extras solicitados estén implementados: el DSP del ecualizador, letras, edición de tags, USB OTG explícito, Android Auto certificado, widget de launcher, crossfade real, sleep timer, backup y compartir como tono requieren trabajo adicional y pruebas en dispositivos. No distribuir como “completo” sin cerrar la lista de producción al final.

## 1. Análisis técnico y stack

- **Riverpod 2**: estado reactivo y dependencias testeables por feature; para un reproductor que combina catálogo, permisos y streams de audio permite providers pequeños y reemplazables en pruebas. Se evita acoplar widgets al MediaStore o al motor de audio.
- **Clean Architecture pragmática**: `domain` (Song y contrato), `data` (MediaStore + caché), `presentation` (controladores y UI), y `core` compartido (audio, tema, localización).
- **just_audio + audio_service + audio_session**: just_audio gestiona playlist/seek/velocidad y decodificación admitida por Android; audio_service presenta la sesión y controles de medios del sistema; audio_session aplica el modo de audio/interrupciones. Evita mantener un motor de reproducción propio.
- **on_audio_query**: consulta la colección externa indexada por MediaStore. Android indexa incrementalmente, por ello la aplicación consulta de nuevo el índice al iniciar en vez de leer byte a byte toda la tarjeta. El permiso de audio es independiente por versión Android.
- **Hive CE** almacena la última instantánea del catálogo y preferencias pequeñas (favoritos/listas/ajustes); SharedPreferences se reserva para configuración sencilla.
- Material 3, paletas dinámicas en Android compatible y tema sistema/claro/oscuro. `AppStrings` contiene un catálogo ES/EN inicial; aún hay textos de pantallas sin externalizar y deben migrarse a ARB antes de lanzamiento.

Versiones con rangos compatibles declarados en `pubspec.yaml`. Para releases se debe resolver y guardar `pubspec.lock` con la versión estable de Flutter instalada, ejecutar `flutter pub get` y validar en CI/dispositivos reales.

## 2. Estructura, dependencias y Android

```text
lib/
  core/audio/                 PlayerHandler (audio_service + just_audio)
  core/l10n/                  Catálogo ES/EN
  core/theme/                 Tema M3, paleta dinámica y persistencia
  features/library/domain/    Song y contrato de repositorio
  features/library/data/      Adaptador MediaStore y caché Hive
  features/library/presentation/
  features/player/presentation/
  features/playlists/presentation/
  features/equalizer/presentation/
  features/settings/presentation/
  features/shell/presentation/
  shared/widgets/             SongTile y controles reutilizables
android/app/src/main/         Manifest Android, permisos, servicio y launcher icon
```

`pubspec.yaml` contiene las dependencias activas. Android usa `minSdk 21`, `targetSdk 35`, `READ_MEDIA_AUDIO`, compatibilidad `READ_EXTERNAL_STORAGE` hasta API 32, `POST_NOTIFICATIONS`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, wake lock y Bluetooth Connect. El permiso de notificaciones se solicita sin bloquear el acceso a música. No se solicita `MANAGE_EXTERNAL_STORAGE`: sería excesivo para una aplicación musical y puede impedir aprobación de Play Store.

Para medios externos visibles mediante MediaStore basta el acceso de audio concedido. OTG que no se haya montado/indexado por Android requiere un flujo SAF (`ACTION_OPEN_DOCUMENT_TREE`) separado; actualmente no se concede acceso arbitrario a cualquier USB.

## 3. Modelos, almacenamiento y core

- `Song`: identificador MediaStore, URI, título/artista/álbum, duración, año, pista, tamaño lógico y fecha de alta.
- `LibraryRepository`: contrato de permisos, lectura de caché y consulta de biblioteca.
- `AudioRepository`: implementación Android; filtra filas sin URI/duración y conserva snapshot serializable en Hive.
- `PlayerHandler`: playlist, selección de canción, shuffle/repeat, seek, estado de reproducción, audio focus/interrupciones, MediaSession y controles de notificación/lockscreen.
- Hive usa mapas/listas primitivos para no depender de generación de adaptadores; una siguiente iteración debe versionar el formato y migrar el cache.

## 4. Pantallas incluidas

- Inicio con onboarding de permiso, resumen y últimas canciones indexadas.
- Biblioteca con filtro local en tiempo real, canciones, agrupación de álbumes/artistas y punto de entrada para carpetas. La categoría carpetas es informativa; falta una navegación de árbol real.
- Lista de reproducción con reproducción, cola, favoritos y CRUD básico de playlists locales (crear/renombrar/eliminar/agregar y reordenar).
- Now Playing con seek, reproducción/anterior/siguiente, shuffle/repeat, velocidad de 0.5x a 2x y favorito.
- Ecualizador con 10 controles visuales, presets y preamp persistidos. **Los controles aún no están conectados a DSP/AudioEffect nativo**, los switches de efectos adicionales se muestran inactivos deliberadamente.
- Ajustes de apariencia, mínimo de duración y preferencias de reproducción. El crossfade es solo una preferencia de UI y todavía no transforma transiciones.
- Mini-player persistente entre tabs, modo oscuro/claro/sistema y Material You.

## 5. Widgets y utilidades compartidas

`SongTile`, `MiniPlayer`, cards de inicio y controles de navegación están desacoplados de los datos de origen. El artwork utiliza placeholder; para producción incorporar carátulas del MediaStore/embedded con caché de tamaño limitado (LRU), y no retener bitmaps de alta resolución en listas virtualizadas. Las listas usan `ListView.builder` para virtualización; las secciones pequeñas usan listas directamente.

## 6. Pruebas, compilación, firma y publicación

### Requisitos y ejecución

1. Instala Flutter estable y Android SDK/Build Tools 35, Java 17 y un dispositivo/emulador Android API 21+.
2. Desde la raíz: `flutter pub get`, luego `flutter analyze` y `flutter test`.
3. Ejecuta `flutter run` en Android. Concede permiso de audio; para verificar la notificación prueba reproducir y salir de la app.
4. En esta sesión no hay Flutter/Dart instalados en el entorno; por ello no se ha podido ejecutar analyzer, tests ni build. No considerar verificado hasta hacerlo en CI.

### Tests recomendados antes de release

- **Unitarios**: conversión Song JSON, filtro/orden del catálogo, playlist CRUD y shuffle/repeat.
- **Widget**: permiso denegado/concedido, biblioteca vacía, búsquedas sin coincidencias, mini-player y estados de error.
- **Integración Android**: API 21/32/33/35, notificación denegada, focus/llamadas, Bluetooth y auriculares, rotación, SD retirada, URI no reproducible, pistas corruptas, foreground service y ahorro de batería.
- Mockear `LibraryRepository` y `PlayerHandler`; no requerir MediaStore físico en unit tests.

### Firma y Play Store

1. Crea un keystore privado y guárdalo fuera del repositorio. Declara sus datos por variables de entorno o `key.properties` local ignorado por Git; nunca subas secretos.
2. Configura `signingConfigs.release` en `android/app/build.gradle` y sustituye el `signingConfig signingConfigs.debug` de ejemplo.
3. Incrementa `version` en `pubspec.yaml`; ejecuta `flutter build appbundle --release`.
4. Prueba el AAB firmado en un track interno. Completa ficha, clasificación, política de privacidad y declaración de permisos; justifica lectura de audio como funcionalidad central. `POST_NOTIFICATIONS` debe poder rechazarse sin dejar inutilizable la biblioteca.
5. Revisa requisitos de target API vigentes de Play en la fecha de publicación, políticas de foreground service, declaración de datos, pruebas de formato y crash reporting.

### Antes de producción (bloqueadores)

- Conectar bandas/presets y efectos a `AndroidEqualizer`/AudioEffect del `AudioSessionId`, aplicar por canción y verificar rangos reales en OEMs.
- Completar modelos Album/Artist/Genre/Folder, filtros y clasificación, playlists M3U/PLS import/export y historial/reproducciones.
- Leer artwork/caratulas y `.lrc`, ampliar tags técnicos y edición segura de metadatos.
- Implementar crossfade, timer, restauración de cola, tratamiento explícito de error/URI corruptas y controles de volumen.
- SAF para SD/USB no indexados, Android Auto validado, widget de pantalla de inicio y acciones de compartir/tono sujetas a permiso/API.
- Persistir el estado de theme/locale entre inicios y añadir migraciones, logger local con rotación, políticas de datos y pruebas de accesibilidad.
