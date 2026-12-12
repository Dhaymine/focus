import 'dart:math' as math;

/// Height of one hour in the timetable grid, in logical pixels.
///
/// The user controls it with a slider ("density") or asks for the whole day to
/// fit the screen. Only the drawing changes: the timetable data, the events
/// and their times are never touched.
const double kDefaultHourHeight = 60;

/// Smallest row height that still keeps a one-line activity title readable.
const double kMinHourHeight = 24;
const double kMaxHourHeight = 120;

/// Screens shorter than this (a phone turned sideways) get the compact
/// timetable header so the grid keeps as much height as possible.
const double kCompactHeight = 500;

double clampHourHeight(double value) =>
    value.clamp(kMinHourHeight, kMaxHourHeight).toDouble();

/// True when all 24 hours can be shown without scrolling at the smallest
/// readable row height.
bool dayFitsViewport(double viewportHeight) =>
    viewportHeight / 24 >= kMinHourHeight;

/// The hour height that makes 24 hours exactly fill [viewportHeight].
/// Never below [kMinHourHeight]: on a screen too short for that the grid keeps
/// the readable minimum and stays scrollable.
double fitHourHeight(double viewportHeight) =>
    clampHourHeight(math.max(kMinHourHeight, viewportHeight / 24));

/// The row height to draw with: the fitted one when [fitDay] is on, otherwise
/// the saved preference.
double effectiveHourHeight({
  required double stored,
  required bool fitDay,
  required double viewportHeight,
}) => fitDay ? fitHourHeight(viewportHeight) : clampHourHeight(stored);

bool isCompactHeight(double height) => height < kCompactHeight;
