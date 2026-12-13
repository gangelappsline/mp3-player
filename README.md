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

## 2. Cómo está organizado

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
    settings.dart           Tema y duración mínima (SharedPreferences)
  features/                 Pantallas, una carpeta por pestaña
    home/home_page.dart     Inicio + solicitud de permiso
    library/library_page.dart  Canciones, álbumes, artistas y búsqueda
    player/now_playing_page.dart  Reproductor + carátula deslizable con efectos
    player/live_cover.dart  Los 5 efectos visuales (CustomPainter)
    player/beat.dart        Pulso sincronizado con la música (Beat, SongShape, BeatClock)
    player/mini_player.dart, player_provider.dart
    playlists/playlists_page.dart  Favoritos y listas
    equalizer/equalizer_page.dart
    settings/settings_page.dart
  widgets/song_tile.dart    Fila de canción reutilizada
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

## 3. Marca e iconos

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

## 4. Carátula animada (Now Playing)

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

## 5. Cómo modificar cosas (recetas)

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

## 6. Decisiones que conviene conocer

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

## 7. Android

* `minSdk 21`, `targetSdk 35`, Kotlin 2.1 y AGP 8.7.
* Permisos: `READ_MEDIA_AUDIO` (13+), `READ_EXTERNAL_STORAGE` (≤12),
  `POST_NOTIFICATIONS`, `FOREGROUND_SERVICE(_MEDIA_PLAYBACK)`, `WAKE_LOCK`,
  `BLUETOOTH_CONNECT`. No se pide `MANAGE_EXTERNAL_STORAGE`.
* El permiso de notificaciones se pide **después** del de audio y, si se
  rechaza, la app sigue funcionando (solo se pierden los controles de la
  notificación).
* `android:name="${applicationName}"` lo sustituye el plugin de Flutter en el
  build; no hay que rellenarlo a mano.

## 8. Pruebas

```bash
flutter test
```

* `test/song_test.dart`: serialización de `Song` y formato de duraciones.
* `test/beat_test.dart`: pulso (`Beat`), patrones estables por canción
  (`SongShape`) y orden de los efectos.
* `test/player_state_test.dart`: lógica pura de `PlayerState` (pista actual,
  saltos, repetición, `copyWith`).

Los tests actuales no necesitan dispositivo ni plugins de Android. Para probar
la UI con un reproductor falso se puede sobreescribir `audioHandlerProvider` con
un doble de `AudixaAudioHandler`.

## 9. Pendientes

Cosas que **no** están implementadas (aparecen en la UI como tal, sin simularlas):

1. **Ecualizador real.** Los ajustes se guardan, pero falta conectar el audio:
   crear un `AudioPipeline(androidAudioEffects: [AndroidEqualizer()])` al
   construir el `AudioPlayer`, leer `equalizer.parameters` (cada fabricante
   expone sus propias bandas) y mapear los 10 controles de la UI con
   `band.setGain()`. Bass boost, virtualizer y reverb necesitan
   `android.media.audiofx` mediante un plugin nativo.
2. **Carátulas.** `SongTile` y Now Playing usan un icono; falta leer artwork de
   MediaStore con caché en memoria.
3. **Crossfade / gapless reales.** Solo existe la decodificación normal de
   just_audio; un crossfade necesita dos reproductores en paralelo.
4. **Cola persistente.** Al reiniciar la app la cola se pierde.
5. **Carpetas / USB no indexado.** Requiere un flujo SAF
   (`ACTION_OPEN_DOCUMENT_TREE`).
6. **Importar/exportar listas (M3U/PLS)**, letras `.lrc` y edición de etiquetas.
7. **Firma de release.** `android/app/build.gradle` usa la firma de debug a
   propósito; configura un keystore propio antes de publicar.

## 10. Cómo probar el motor de audio en un test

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

## 11. Publicar en Play Store (resumen)

1. Crea un keystore fuera del repositorio y guárdalo en `android/key.properties`
   (ya está en `.gitignore`).
2. Añade `signingConfigs.release` en `android/app/build.gradle`.
3. Sube `version` en `pubspec.yaml` y ejecuta
   `flutter build appbundle --release`.
4. Prueba en un track interno y justifica `READ_MEDIA_AUDIO` como funcionalidad
   central de la app.
