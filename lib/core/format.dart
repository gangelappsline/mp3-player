/// Utilidades de formato compartidas por la UI.
library;

/// `3:07` a partir de milisegundos. Devuelve `0:00` para valores inválidos.
String formatDuration(int milliseconds) {
  final safe = milliseconds < 0 ? 0 : milliseconds;
  final d = Duration(milliseconds: safe);
  final minutes = d.inMinutes;
  final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

/// Igual que [formatDuration] pero para un [Duration].
String formatPosition(Duration position) => formatDuration(position.inMilliseconds);
