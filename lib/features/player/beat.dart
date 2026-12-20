import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Golpe de batería calculado a partir de la posición de reproducción.
///
/// La app reproduce audio local con `just_audio`, que no expone la forma de
/// onda ni una FFT; para que las animaciones "reaccionen" a la música se usa un
/// pulso sincronizado con la posición real: cada [bpm] golpes por minuto se
/// dispara una envolvente. Cuando haya amplitudes reales, basta con exponerlas
/// en [BeatClock] y multiplicarlas por [energy].
@immutable
class Beat {
  const Beat({required this.phase, required this.energy});

  /// Fracción dentro del golpe actual: 0 = justo al golpear, ~1 = justo antes
  /// del siguiente golpe.
  final double phase;

  /// Envolvente del golpe con caída rápida (1 al golpear, 0 antes del próximo).
  final double energy;

  /// Sin pulso: se usa cuando la música está en pausa o no hay pista.
  static const quiet = Beat(phase: 0, energy: 0);

  /// Pulso de [position] con [bpm] golpes por minuto.
  ///
  /// Si [bpm] no es un número positivo válido devuelve [quiet] en vez de
  /// propagar `NaN`/`Infinity` a los `Canvas`.
  static Beat at(Duration position, {double bpm = 100}) {
    if (!bpm.isFinite || bpm <= 0) return quiet;
    final beats = position.inMicroseconds / (60e6 / bpm);
    if (!beats.isFinite) return quiet;
    final phase = beats - beats.floorToDouble();
    return Beat(
      phase: phase.clamp(0.0, 1.0),
      energy: math.pow(1 - phase, 2.4).toDouble(),
    );
  }

  /// Onda suave (sin saltos) para animaciones continuas: 0 → 1 → 0.
  double get breath => 0.5 - 0.5 * math.cos(phase * 2 * math.pi);

  @override
  String toString() => 'Beat(phase: ${phase.toStringAsFixed(2)}, '
      'energy: ${energy.toStringAsFixed(2)})';
}

/// Forma pseudoaleatoria pero **estable** por canción.
///
/// Dos canciones distintas no dibujan el mismo patrón y la misma canción suena
/// igual cada vez que se reproduce (el `Random` se siembra con el id de
/// MediaStore). El tempo también sale de aquí, así que cada pista tiene su
/// propio ritmo visual.
@immutable
class SongShape {
  SongShape._({
    required this.bpm,
    required this.offsets,
    required this.rates,
    required this.stars,
    required this.seed,
  });

  /// Crea la forma de la canción [seed] (normalmente `Song.id`).
  factory SongShape.forSong(int seed, {int bars = 32, int stars = 26}) {
    final random = math.Random(seed);
    return SongShape._(
      seed: seed,
      // 84–132 BPM: el rango típico de música popular.
      bpm: 84 + random.nextDouble() * 48,
      offsets: List<double>.generate(bars, (_) => random.nextDouble()),
      rates: List<double>.generate(bars, (_) => .6 + random.nextDouble() * 2.2),
      stars: List<Offset>.generate(
        stars,
        (_) => Offset(random.nextDouble(), random.nextDouble()),
      ),
    );
  }

  /// Golpes por minuto del pulso visual de la canción.
  final double bpm;

  /// Semilla (id de la canción) de la que salen los patrones.
  final int seed;

  /// Fase (0–1) de cada barra de la onda.
  final List<double> offsets;

  /// Velocidad (rad/s) de cada barra de la onda.
  final List<double> rates;

  /// Posiciones (0–1) de las partículas del fondo.
  final List<Offset> stars;

  int get bars => offsets.length;

  /// Altura (0–1) de la barra [index] en el instante [time] (segundos).
  ///
  /// [energy] es la envolvente del golpe: sin música las barras quedan casi
  /// planas; con un golpe fuerte suben.
  double barHeight(int index, {required double time, required double energy}) {
    final wobble = .5 + .5 * math.sin(time * rates[index] + offsets[index] * math.tan(time));
    // Las barras centrales de la onda se mueven más que las de los extremos.
    final half = math.max(1.0, (bars - 1) / 2);
    final center = 1 - (index - (bars - 1) / 2).abs() / half;
    final base = .12 + .10 * wobble;
    final punch = (.20 + .55 * wobble) * energy * (.35 + .65 * center);
    return (base + punch).clamp(.04, 1.0);
  }

  @override
  bool operator ==(Object other) => other is SongShape && other.seed == seed;

  @override
  int get hashCode => seed.hashCode;
}

/// Reloj de animación sincronizado con la reproducción.
///
/// `PlayerController` entrega la posición cada 250 ms, insuficiente para
/// animar a 60 fps. Este reloj interpola entre actualizaciones (usando el
/// tiempo del `Ticker`) y vuelve a anclar cuando detecta un salto: un *seek*,
/// un cambio de pista o una pausa.
///
/// El `Ticker` solo corre mientras hay música sonando (y el sistema no pide
/// menos animaciones), así que una app en pausa no gasta batería animando.
class BeatClock extends ChangeNotifier {
  BeatClock({required TickerProvider vsync}) {
    _ticker = vsync.createTicker(_onTick);
  }

  late final Ticker _ticker;

  double _seconds = 0; // tiempo total desde que se creó el reloj
  double _musicSeconds = 0; // tiempo acumulado **solo** reproduciendo

  double _anchorMs = 0; // última posición conocida del motor
  double _anchorAt = 0; // valor de `_seconds` cuando se ancló
  bool _playing = false;
  double _speed = 1;
  double _energy = 0; // envolvente suavizada
  bool _animate = true;
  double _bpm = 100;

  /// Segundos acumulados con música sonando (el disco gira con esto, así que
  /// se detiene al pausar). Va multiplicado por la velocidad de reproducción.
  double get musicSeconds => _musicSeconds;

  /// Envolvente del golpe suavizada (0–1).
  double get energy => _energy;

  /// La música está sonando.
  bool get playing => _playing;

  /// Posición interpolada del reproductor.
  Duration get position => Duration(
        milliseconds: (_anchorMs +
                (_playing ? (_seconds - _anchorAt) * 1000 * _speed : 0))
            .round(),
      );

  /// Ajusta el tempo del pulso (lo pone el widget con `SongShape.bpm`).
  set bpm(double value) {
    if (value > 0 && value.isFinite) _bpm = value;
  }

  /// Actualiza el reloj con el estado que publica [PlayerController].
  ///
  /// Se llama en cada rebuild del widget; solo reancla cuando de verdad hace
  /// falta (salto, pausa o cambio de velocidad) para que la animación no
  /// "salte" cada 250 ms.
  void sync({
    required Duration position,
    required bool playing,
    required double speed,
    bool animate = true,
  }) {
    final expected = this.position.inMilliseconds.toDouble();
    final jumped = (position.inMilliseconds - expected).abs() > 700;
    if (jumped || playing != _playing || speed != _speed) {
      _anchorMs = position.inMilliseconds.toDouble();
      _anchorAt = _seconds;
    }
    _playing = playing;
    _speed = speed <= 0 ? 1 : speed;
    _animate = animate;

    final shouldRun = _animate && _playing;
    if (shouldRun && !_ticker.isActive) {
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _ticker.stop();
      _energy = 0;
      notifyListeners();
    }
  }

  void _onTick(Duration elapsed) {
    final previous = _seconds;
    _seconds = elapsed.inMicroseconds / 1e6;
    final dt = (_seconds - previous).clamp(0.0, .1);

    _musicSeconds += dt * _speed;

    // Suavizado exponencial independiente de los fps: sube rápido con el golpe
    // y baja entre golpes.
    // Se usa la posición interpolada (no la del motor, que va con retraso).
    final target = Beat.at(this.position, bpm: _bpm).energy;
    final factor = (1 - math.pow(.0001, dt)).clamp(0.0, 1.0).toDouble();
    _energy += (target - _energy) * factor;
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker
      ..stop()
      ..dispose();
    super.dispose();
  }
}