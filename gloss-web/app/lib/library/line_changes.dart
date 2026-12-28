import 'dart:typed_data';

/// The lines of [after], counted from 0, that [before] does not have in the
/// same order.
Set<int> changedLines(String before, String after) {
  final List<String> old = before.split('\n');
  final List<String> now = after.split('\n');
  int start = 0;
  while (start < old.length && start < now.length && old[start] == now[start]) {
    start++;
  }
  int oldEnd = old.length, end = now.length;
  while (oldEnd > start && end > start && old[oldEnd - 1] == now[end - 1]) {
    oldEnd--;
    end--;
  }
  final int rows = oldEnd - start, columns = end - start;
  if (rows * columns > _limit) {
    final Set<String> known = <String>{...old.getRange(start, oldEnd)};
    return <int>{
      for (int line = start; line < end; line++)
        if (!known.contains(now[line])) line,
    };
  }
  // The longest common run of lines, found from the end.
  final int width = columns + 1;
  final Uint32List common = Uint32List((rows + 1) * width);
  for (int row = rows - 1; row >= 0; row--) {
    for (int column = columns - 1; column >= 0; column--) {
      final int at = row * width + column;
      final int below = common[at + width], beside = common[at + 1];
      common[at] = old[start + row] == now[start + column]
          ? common[at + width + 1] + 1
          : below > beside
          ? below
          : beside;
    }
  }
  final Set<int> changed = <int>{};
  int row = 0, column = 0;
  while (column < columns) {
    if (row < rows && old[start + row] == now[start + column]) {
      row++;
      column++;
    } else if (row < rows &&
        common[(row + 1) * width + column] >=
            common[row * width + column + 1]) {
      row++;
    } else {
      changed.add(start + column);
      column++;
    }
  }
  return changed;
}

/// Above this many pairs of lines the order is not looked at any more.
const int _limit = 4000000;
