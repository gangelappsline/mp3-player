# Audixa — reproductor de música local (Android)

App Flutter para reproducir la música que ya tienes en el teléfono. Este README
está pensado para que cualquiera pueda entender el código en diez minutos y
cambiar cosas sin miedo.

> **Estado:** MVP funcional. Reproduce audio local con notificación y controles
> del sistema, biblioteca con búsqueda, favoritos, listas locales y ajustes.
> Lo que **no** está terminado está listado en [Pendientes](#pendientes).

## 1. Cómo se ejecuta

Requisitos: Flutter **3.27 o superior** (lo pide just_audio 0.10), Android SDK
35, Java 17 y un dispositivo o emulador Android (API 21+).

```bash
flutter pub get
flutter analyze     # debe terminar sin problemas
flutter test        # pruebas unitarias, no necesitan dispositivo
flutter run         # en un teléfono o emulador Android
```

Al abrir, concede el permiso de audio. Para comprobar la reproducción en segundo
plano, dale play, sal de la app y usa la notificación.

## 2. Qué descarga y qué no (importante)

Audixa **no** descarga audio de YouTube, Spotify ni similares. Descargar su
audio incumple sus términos de servicio y, en México, la Ley Federal del Derecho
de Autor: la «copia privada» no ampara obtener el archivo saltándose la
plataforma. Por eso la pestaña **Descubrir** busca solo en catálogos con
licencia abierta:

| Fuente | Cómo se usa | Licencia |
| --- | --- | --- |
| Internet Archive (`archive.org`) | API pública `advancedsearch.php` + `metadata/` | Creative Commons / dominio público, por elemento |

Lo que sí se puede hacer legalmente: buscar en catálogos abiertos, descargar,
reproducir y conservar esos archivos en el teléfono.

## 3. Cómo está organizado

El código está en `lib/` con una sola responsabilidad por archivo. No hay capas
`data/domain/presentation` ni subcarpetas de un archivo: el árbol completo cabe
en una pantalla.

```text
lib/
  main.dart                 Arranque: Hive, ajustes, audio_service y UI
  app_shell.dart            Barra superior, 5 pestañas y mini reproductor
  core/
    audio_handler.dart      Motor de audio (just_audio + audio_service)
    strings.dart            TODOS los textos en español e inglés
    theme.dart              Tema Material 3
    format.dart             Formato de duraciones (0:07, 3:07)
  data/
    song.dart               Modelo Song (único modelo de la app)
  services/                 Lógica y estado, sin widgets
    library.dart            Permiso + escaneo de MediaStore + estado
    local_store.dart        Lectura/escritura en Hive (caché, listas, EQ)
    favorites.dart          Favoritos (Set<int> de ids)
    playlists.dart          CRUD de listas
    equalizer.dart          Ajustes del ecualizador
    catalog.dart            Búsqueda en Internet Archive (API pública, sin clave)
    downloads.dart          Descarga a disco + estado de las descargas
    covers.dart             Carátulas de canciones bajadas de Internet Archive
    settings.dart           Tema, duración mínima y reproducción (SharedPreferences)
  features/                 Pantallas, una carpeta por pestaña
    home/home_page.dart     Inicio + solicitud de permiso
    library/library_page.dart  Canciones, álbumes, artistas y búsqueda
    player/now_playing_page.dart  Reproductor + carátula deslizable con efectos
    player/live_cover.dart  Los 5 efectos visuales (CustomPainter)
    player/beat.dart        Pulso sincronizado con la música (Beat, SongShape, BeatClock)
    player/mini_player.dart, player_provider.dart
    playlists/playlists_page.dart  Favoritos y listas
    equalizer/equalizer_page.dart
    discover/discover_page.dart  Búsqueda en el catálogo libre + descarga
    settings/settings_page.dart
  widgets/song_tile.dart    Fila de canción reutilizada (tap + pulsación larga)
  widgets/song_actions_sheet.dart  Hoja de acciones y picker de listas
  widgets/brand_mark.dart   Triángulo con onda del logo (dibujado, sin PNG)
```

Cómo encaja todo:

```text
UI (features/)  →  providers (services/ y player_provider.dart)  →  audio_handler / local_store
```

* Los widgets **nunca** hablan con Android ni con el disco: leen providers de
  Riverpod y llaman a sus métodos.
* `LocalStore` es el único sitio que conoce las claves guardadas.
* `AudixaAudioHandler` es el único sitio que conoce `just_audio`.

## 4. Descubrir (catálogo y descargas)

Pestaña **Descubrir** (`lib/features/discover/discover_page.dart`):

1. Se escribe un artista, álbum o género (hay sugerencias al abrir).
2. `ArchiveCatalog` busca en las colecciones `netlabels`, `audio_music` y
   `opensource_audio`, y pide los metadatos de cada resultado para obtener la
   URL del **MP3/OGG** (se prefiere MP3 porque cualquier Android lo reproduce).
3. Cada tarjeta muestra título, artista, **licencia** y duración, con un botón
   de descarga y progreso real (`DownloadsController`).
4. Al terminar, el botón se convierte en *Reproducir*, se avisa con un SnackBar
   y la pista queda en la biblioteca.

Los archivos se guardan en `<documentos de la app>/Audixa/`. No se usa la
carpeta pública `Música/` porque desde Android 10 una app no puede escribir ahí
sin SAF o MediaStore. Para que las pistas aparezcan en la biblioteca aunque
MediaStore no las indexe, `DownloadsController` guarda cada descarga en
`library/downloaded_songs` (Hive) y `LibraryController` las une a lo escaneado,
sin duplicar las que sí indexó MediaStore.

| Quiero… | Dónde |
| --- | --- |
| Añadir otra fuente (p. ej. Jamendo) | Un servicio con la misma forma que `ArchiveCatalog` y una pestaña o filtro en Descubrir |
| Cambiar en qué colecciones busca | `ArchiveCatalog.collections` |
| Cambiar la carpeta o el nombre del archivo | `LibraryDownloader.targetDirectory` y `fileNameFor` |
| Cambiar cuántos resultados se piden | `CatalogTrack search(..., limit:)` (por defecto 12; cada resultado es una petición de metadatos) |

## 5. Marca e iconos

Todo lo visual de la marca vive en `assets/branding/` y `lib/core/theme.dart`:

| Elemento | Archivo |
| --- | --- |
| Logo original (1600×1600) | `assets/branding/audixa_logo.png` |
| Icono generado para la UI | `assets/branding/audixa_icon.png` |
| Paleta y degradado | `lib/core/theme.dart` (`violet`, `magenta`, `cyan`, `brandGradient`) |
| Marca dibujada (triángulo + onda) | `lib/widgets/brand_mark.dart` |
| Iconos de Android | `android/app/src/main/res/mipmap-*` |
| Icono de la notificación | `android/app/src/main/res/drawable/ic_audixa_notification.xml` |

Los iconos de Android **no se editan a mano**: salen del logo con

```bash
pip install pillow
python3 tool/generate_icons.py
```

El script escribe `mipmap-mdpi…xxxhdpi/ic_launcher{,_round,_foreground,_monochrome}.png`
(48 → 192 px) y el `ic_launcher.png` que usa la UI. Los iconos adaptativos
(Android 8+) están en `mipmap-anydpi-v26/ic_launcher.xml` con fondo
`@color/ic_launcher_background` y capa frontal; Android 13+ usa la capa
`monochrome` para los iconos temáticos.

Si cambias el logo, reemplaza `assets/branding/audixa_logo.png` y vuelve a
ejecutar el script. El icono de la notificación debe ser una **silueta plana**
(Android la pinta de blanco a 24 dp); por eso es un vector aparte.

## 6. Carátula animada (Now Playing)

La carátula de "Reproduciendo" no es una imagen: es un `CustomPainter` que se
redibuja con el pulso de la canción y **se desliza en horizontal** para cambiar
de efecto.

| Gestos / controles | Qué hace |
| --- | --- |
| Swipe izquierda / derecha sobre la carátula | Pasa al siguiente / anterior efecto (se inclina en 3D al arrastrar) |
| Bolitas bajo la carátula | Salta a un efecto concreto |
| Icono de la barra superior | Abre la hoja "Efectos visuales" (alternativa accesible al swipe) |

Vista previa de los cinco: `docs/now_playing_effects_preview.png`.

Efectos (`lib/features/player/live_cover.dart`):

1. **Vinilo** — disco girando (~5 s/vuelta) con surcos, destello y etiqueta
   degradada; el título va fijo encima.
2. **Ondas** — tres ondas orgánicas que salen del centro en cada golpe, con
   radios de audio alrededor.
3. **Órbitas** — estrellas que se encienden con el golpe y siete planetas
   orbitando a velocidades distintas.
4. **Ecualizador** — 32 barras radiales + onda senoidal central.
5. **Portada** — el título grande con un anillo que late.

### Cómo reacciona a la música

`just_audio` reproduce audio local y **no** expone forma de onda ni FFT, así que
no hay amplitud real. `beat.dart` genera un pulso a partir de la posición del
motor:

- `Beat.at(position, bpm)` → envolvente con caída rápida en cada golpe.
- `SongShape.forSong(id)` → tempo (84–132 BPM) y patrones **estables por
  canción** (el `Random` se siembra con `Song.id`), así cada pista tiene su
  propio ritmo visual y no cambia al volver a ella.
- `BeatClock` → interpola entre las actualizaciones de `PlayerController`
  (cada 250 ms) a 60 fps con un `Ticker`, y reancla al hacer *seek*, cambiar de
  pista o pausar. El ticker **solo corre mientras suena música**, y respeta
  `MediaQuery.disableAnimations` (accesibilidad).

Cuando exista amplitud real, el único cambio necesario es alimentar
`BeatClock.energy` con ella (o multiplicar la envolvente por un factor medido)
y añadir la fuente en `_onTick`.

### Recetas

| Quiero… | Dónde |
| --- | --- |
| Añadir un efecto | Un valor en `LiveStyle`, su `icon`/`label` en `live_cover.dart`, una rama en `paint` y su `_paintX` |
| Traducir los nombres de los efectos | `core/strings.dart` (`effectVinyl`, `effectRipple`, …) |
| Cambiar el tempo visual | `SongShape.forSong` (rango de BPM) |
| Que las animaciones se muevan más/menos | `SongShape.barHeight` y las constantes de cada `_paintX` |
| Mover la carátula a otra pantalla | `LiveCover` + `BeatClock` son independientes de `NowPlayingPage` |

## 7. Cola de reproducción y acciones por canción

**Mantener pulsada** una fila (biblioteca, inicio, listas, favoritos y la cola)
abre la hoja de acciones (`lib/widgets/song_actions_sheet.dart`):

| Acción | Qué hace |
| --- | --- |
| **Reproducir** | Arranca la cola de esa pantalla desde esa pista (o solo esa canción si la pantalla no tiene contexto) |
| **Agregar a la cola de reproducción** | Añade al final **sin cortar** lo que suena. Si no había cola, la prepara y suena. El aviso permite abrir la cola. |
| **Añadir a favoritos** / **Quitar de favoritos** | Mismo estado que el corazón de "Reproduciendo" |
| **Agregar a lista** | Elige una lista existente (marca las que ya la tienen) o crea una nueva y añade la canción en el mismo paso |

La hoja de **Cola** (arriba a la derecha en "Reproduciendo") permite:

* tocar una pista para saltar a ella,
* **deslizar a izquierda o derecha** para quitarla,
* el icono de la papelera para vaciar la cola,
* mantener pulsada una pista para ver sus acciones.

Cómo está implementado:

* `AudixaAudioHandler.addToQueue` usa `addAudioSource` (just_audio 0.10); ya no
  hace falta recargar la cola con `setQueue` para añadir una pista.
* `PlayerController.enqueue` actualiza el estado de inmediato (la lista se ve al
  instante) y `_guard` publica cualquier fallo del motor como `PlayerState.error`.
* `removeFromQueue` / `clearQueue` existen en el handler y en el controlador, y
  `test/queue_test.dart` los prueba con un doble del motor (sin Android).

Vista previa: `docs/song_actions_preview.png`.

## 8. Cómo modificar cosas (recetas)

| Quiero… | Dónde |
| --- | --- |
| Cambiar un texto o traducirlo | `core/strings.dart` (añade el getter y úsalo con `AppStrings.of(context)`) |
| Añadir un idioma | `AppStrings.supportedLocales` + las ramas `_t('es', 'en')` |
| Cambiar colores o tipografías | `core/theme.dart` |
| Cambiar el logo o los iconos | `assets/branding/` + `python3 tool/generate_icons.py` |
| Añadir un campo a las canciones | `data/song.dart` (constructor, `toJson`, `fromJson`) y `LibraryService._toSong` |
| Cambiar cómo se filtra la biblioteca | `LibraryController._state()` en `services/library.dart` |
| Añadir un ajuste nuevo | `services/settings.dart` (`Settings`, `copyWith`, `load`, clave `static const`) |
| Añadir una pestaña | `app_shell.dart` (lista `tabs`) y una carpeta en `features/` |
| Tocar la notificación / controles del sistema | `core/audio_handler.dart` (`_broadcastState`) |
| Cambiar una lista de reproducción | `services/playlists.dart` |
| Ecualizador | `services/equalizer.dart` + `features/equalizer/equalizer_page.dart` |

## 9. Decisiones que conviene conocer

* **Un modelo, varios estados.** `Song` es inmutable y se guarda como `Map` en
  Hive. Favoritos y listas guardan solo `id`, así que nunca quedan
  desincronizados si el archivo se mueve.
* **Estado explícito.** Cada pantalla recibe un objeto de estado claro
  (`LibraryState`, `PlayerState`) con estados de carga y error incluidos.
  Nada de `bool` sueltos repartidos por widgets.
* **Un solo temporizador.** `PlayerController` consulta la posición 4 veces por
  segundo mientras hay reproducción; el resto de la UI solo escucha.
* **just_audio 0.10 (API de playlist).** La cola se carga con
  `AudioPlayer.setAudioSources(...)` + `initialIndex`. En
  `just_audio` 0.9 ese método **no existe** (se usaba `ConcatenatingAudioSource`),
  por eso el `pubspec` exige `just_audio: ^0.10.6`, que pide Flutter 3.27+.
  Los errores del motor llegan por `errorStream` (`PlayerException`), no por
  `playbackEventStream.onError`; las fuentes rotas se saltan con
  `maxSkipsOnError`. API:
  <https://pub.dev/documentation/just_audio/latest/just_audio/AudioPlayer-class.html>
* **El paquete es `just_audio`, no `audioplayers`.** Son dos plugins distintos
  con APIs distintas; este proyecto usa `just_audio` porque es el motor que
  integra `audio_service` para la notificación y el lockscreen.
* **Favoritos compartidos.** `favoritesProvider` es la única fuente de verdad,
  por eso el corazón y la lista de favoritos se actualizan a la vez.
* **Errores visibles.** Si una pista no se puede abrir (archivo movido,
  corrupto), `NowPlayingPage` muestra un aviso en vez de fallar en silencio.
* **WhatsApp fuera.** `isWhatsAppPath()` (`services/library.dart`) detecta
  cualquier ruta dentro de una carpeta de WhatsApp (`…/WhatsApp/…`,
  `Android/media/com.whatsapp/…`, `com.whatsapp.w4b/…`) y tanto
  `LibraryService.scan()` como `LibraryController._state()` la descartan: los
  audios recibidos (notas de voz, reenviados) nunca aparecen ni se reproducen,
  aunque estén en un caché antiguo.
* **La configuración de reproducción se guarda.** Aleatorio, repetición y
  velocidad viven en `Settings` (SharedPreferences). Al cambiarlos en
  "Reproduciendo", `PlayerController` los persiste; al abrir la app, `main()`
  los restaura en el motor (`setShuffleMode`/`setRepeatMode`/`setSpeed`), así
  la siguiente sesión empieza igual que terminó la anterior.
* **Carátulas por nombre de pista.** `services/covers.dart` busca en Internet
  Archive (la misma fuente abierta de «Descubrir») un elemento cuyo título y
  artista coincidan con la canción y baja su imagen a
  `<documentos>/Audixa/covers/`. La ruta se guarda en Hive (`library/covers`),
  con marca de «sin carátula» para los negativos: cada imagen se descarga una
  vez y las que no hay no se reintentan. `SongTile` y el mini reproductor la
  muestran; si falla, se ve el icono de siempre.

## 10. Android

* `minSdk 21`, `targetSdk 35`, Kotlin 2.1 y AGP 8.7.
* Permisos: `READ_MEDIA_AUDIO` (13+), `READ_EXTERNAL_STORAGE` (≤12),
  `POST_NOTIFICATIONS`, `FOREGROUND_SERVICE(_MEDIA_PLAYBACK)`, `WAKE_LOCK`,
  `BLUETOOTH_CONNECT` e `INTERNET` (Descubrir). No se pide
  `MANAGE_EXTERNAL_STORAGE` ni acceso a carpetas públicas.
* El permiso de notificaciones se pide **después** del de audio y, si se
  rechaza, la app sigue funcionando (solo se pierden los controles de la
  notificación).
* `android:name="${applicationName}"` lo sustituye el plugin de Flutter en el
  build; no hay que rellenarlo a mano.

## 11. Pruebas

```bash
flutter test
```

* `test/song_test.dart`: serialización de `Song` y formato de duraciones.
* `test/beat_test.dart`: pulso (`Beat`), patrones estables por canción
  (`SongShape`) y orden de los efectos.
* `test/catalog_test.dart`: búsqueda y parseo de Internet Archive con un
  `MockClient` (sin red), licencias, duraciones y serialización.
* `test/queue_test.dart`: agregar a la cola (sin cortar la canción actual),
  `enqueueAll`, quitar, vaciar y errores del motor, con un doble del handler.
* `test/now_playing_test.dart`: pantalla completa — carátula animada, hoja de
  efectos, hoja de cola, pulsación larga (encolar) y crear lista + añadir.
* `test/library_test.dart`: el filtro de carpetas de WhatsApp (`isWhatsAppPath`,
  `scan()` con una consulta falsa de MediaStore y el estado del controlador).
* `test/playback_settings_test.dart`: aleatorio/repetición/velocidad se guardan
  en SharedPreferences y `PlayerController` los persiste al cambiarlos.
* `test/covers_test.dart`: `CoverService` con `MockClient` (sin red): búsqueda
  por título+artista, descarga, caché en disco, negativos y peticiones
  compartidas.

`AudixaAudioHandler(enableAudioEngine: false)` permite probar la cola y la UI en
`flutter test` sin just_audio ni `audio_session` (no hay plataformas en el
entorno de pruebas).
* `test/player_state_test.dart`: lógica pura de `PlayerState` (pista actual,
  saltos, repetición, `copyWith`).

Los tests actuales no necesitan dispositivo ni plugins de Android. Para probar
la UI con un reproductor falso se puede sobreescribir `audioHandlerProvider` con
un doble de `AudixaAudioHandler`.

## 12. Pendientes

Cosas que **no** están implementadas (aparecen en la UI como tal, sin simularlas):

1. **Ecualizador real.** Los ajustes se guardan, pero falta conectar el audio:
   crear un `AudioPipeline(androidAudioEffects: [AndroidEqualizer()])` al
   construir el `AudioPlayer`, leer `equalizer.parameters` (cada fabricante
   expone sus propias bandas) y mapear los 10 controles de la UI con
   `band.setGain()`. Bass boost, virtualizer y reverb necesitan
   `android.media.audiofx` mediante un plugin nativo.
2. **Carátulas.** Ya se bajan de Internet Archive por nombre de pista (ver
   `services/covers.dart`); falta aprovechar el artwork incrustado en los
   archivos (MediaStore `ALBUM_ART`) cuando exista, sin usar la red.
3. **Crossfade / gapless reales.** Solo existe la decodificación normal de
   just_audio; un crossfade necesita dos reproductores en paralelo.
4. **Cola persistente.** Al reiniciar la app la cola se pierde.
5. **Carpetas / USB no indexado.** Requiere un flujo SAF
   (`ACTION_OPEN_DOCUMENT_TREE`).
6. **Más catálogos en Descubrir.** Jamendo o Free Music Archive necesitan clave
   de API; la interfaz ya está pensada para añadirlos como servicios.
7. **Importar/exportar listas (M3U/PLS)**, letras `.lrc` y edición de etiquetas.
8. **Firma de release.** `android/app/build.gradle` usa la firma de debug a
   propósito; configura un keystore propio antes de publicar.

## 13. Cómo probar el motor de audio en un test

`audioHandlerProvider` se sobreescribe en `main()`, así que cualquier test de UI
puede inyectar un doble sin tocar Android:

```dart
final handler = FakeAudioHandler(); // extiende AudixaAudioHandler o BaseAudioHandler
await tester.pumpWidget(ProviderScope(
  overrides: [audioHandlerProvider.overrideWithValue(handler)],
  child: const MaterialApp(home: NowPlayingPage()),
));
```

`LocalStore` también es un `Provider`, así que se puede sustituir por una
implementación en memoria para probar favoritos y listas.

## 14. Publicar en Play Store (resumen)

1. Crea un keystore fuera del repositorio y guárdalo en `android/key.properties`
   (ya está en `.gitignore`).
2. Añade `signingConfigs.release` en `android/app/build.gradle`.
3. Sube `version` en `pubspec.yaml` y ejecuta
   `flutter build appbundle --release`.
4. Prueba en un track interno y justifica `READ_MEDIA_AUDIO` como funcionalidad
   central de la app.
