/// Editing steps shared by the canvas, the commands and the shortcut list, so
/// that all of them move by the same amount.
library;

/// Arrow-key nudge distance in blocks, and the Shift-modified nudge.
const double huiNudgeStep = 0.05;
const double huiNudgeStepLarge = 0.25;

/// Depth change per z-order step, in blocks.
///
/// Depth is not a layout axis: it only decides which icon draws over which
/// (`canvas_scene.dart` paints larger `z` first), and click dispatch is
/// declaration order regardless (`MenuSessionManager.java:170-203`). A
/// hundredth of a block reorders the draw without moving anything a player
/// could measure.
const double huiDepthStep = 0.01;
