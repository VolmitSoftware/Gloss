import '../preview_expr.dart';

/// `MarkerRuntime.scale`: the size of a marker, 1 when `distanceScale` comes to
/// no number.
double markerScale(String? distanceScale, PExprScope scope) {
  if (distanceScale == null || distanceScale.trim().isEmpty) return 1;
  try {
    final double scale = evalNumber(parsePreviewExpr(distanceScale), scope);
    return scale.isFinite ? scale.clamp(.01, 16) : 1;
  } on PExprException {
    return 1;
  }
}
