import 'dart:collection';
import 'dart:math';
import 'package:flame/components.dart';

/// Isometric 3D obstacle footprint (ellipse in 1440x810 world coordinates).
class WorldObstacle {
  final double cx;
  final double cy;
  final double rx;
  final double ry;

  const WorldObstacle(this.cx, this.cy, this.rx, this.ry);

  bool contains(double x, double y, {double padding = 14.0}) {
    final dx = (x - cx) / (rx + padding);
    final dy = (y - cy) / (ry + padding);
    return (dx * dx + dy * dy) <= 1.0;
  }

  /// Pushes a point cleanly outside the obstacle perimeter if it falls inside.
  Vector2 pushOut(Vector2 p, {double padding = 18.0}) {
    final dx = p.x - cx;
    final dy = p.y - cy;
    final nx = dx / (rx + padding);
    final ny = dy / (ry + padding);
    final len = sqrt(nx * nx + ny * ny);
    if (len >= 1.0) return p;
    final angle = len < 0.001 ? pi * 0.5 : atan2(ny, nx);
    return Vector2(
      (cx + cos(angle) * (rx + padding + 4.0)).clamp(110.0, 1330.0),
      (cy + sin(angle) * (ry + padding + 4.0)).clamp(160.0, 735.0),
    );
  }
}

/// Isometric 3D World Collision & A* Pathfinding Engine.
/// Ensures the player character NEVER clips through the campfire, 3D stone bakery,
/// 1944 truck, houses, or production buildings — smoothly walking around them!
class VillageNavigation {
  static const double worldW = 1440.0;
  static const double worldH = 810.0;
  static const double cellSize = 36.0;
  static const int cols = 40; // 1440 / 36
  static const int rows = 23; // ~810 / 36

  static const List<WorldObstacle> obstacles = [
    // Campfire pit right beside the bench (bench is at 660, 382)
    WorldObstacle(723, 396, 36, 22),
    // 3D Stone Bakery (Ahıska Taş Fırını)
    WorldObstacle(475, 472, 54, 34),
    // 1944 Pickup Truck
    WorldObstacle(674, 628, 62, 34),
    // Village Houses core footprint
    WorldObstacle(684, 178, 138, 66),
    // Mine entrance footprint
    WorldObstacle(1120, 200, 118, 64),
    // Woodchopper workshop footprint
    WorldObstacle(1216, 342, 108, 60),
    // Market stalls footprint
    WorldObstacle(186, 488, 106, 56),
    // Depot barn footprint
    WorldObstacle(815, 595, 118, 64),
    // Apiary hives footprint
    WorldObstacle(1230, 665, 110, 60),
    // Farm plot terrace footprint
    WorldObstacle(248, 322, 152, 82),
  ];

  /// Returns true if (x, y) is walkable and free of 3D world obstacles.
  static bool isWalkable(double x, double y) {
    if (x < 105 || x > 1335 || y < 155 || y > 740) return false;
    for (final ob in obstacles) {
      if (ob.contains(x, y)) return false;
    }
    return true;
  }

  /// Snaps a target point outside any obstacle so the character walks cleanly to its edge.
  static Vector2 snapToWalkable(Vector2 target) {
    var p = Vector2(target.x.clamp(110.0, 1330.0), target.y.clamp(160.0, 735.0));
    for (int pass = 0; pass < 3; pass++) {
      bool moved = false;
      for (final ob in obstacles) {
        if (ob.contains(p.x, p.y)) {
          p = ob.pushOut(p);
          moved = true;
        }
      }
      if (!moved) break;
    }
    return p;
  }

  /// Checks if the straight segment between [a] and [b] is completely obstacle-free.
  static bool hasLineOfSight(Vector2 a, Vector2 b) {
    final dist = a.distanceTo(b);
    final steps = max(2, (dist / 16.0).ceil());
    for (int i = 1; i < steps; i++) {
      final t = i / steps;
      final x = a.x + (b.x - a.x) * t;
      final y = a.y + (b.y - a.y) * t;
      if (!isWalkable(x, y)) return false;
    }
    return true;
  }

  /// Computes a smooth, obstacle-avoiding waypoint path from [start] to [goal].
  static List<Vector2> findPath(Vector2 start, Vector2 rawGoal) {
    final goal = snapToWalkable(rawGoal);
    if (start.distanceTo(goal) < 8.0) return [goal];
    if (hasLineOfSight(start, goal)) return [goal];

    final startCell = _toCell(start);
    final goalCell = _toCell(goal);

    final open = SplayTreeSet<_Node>((a, b) {
      final cmp = a.f.compareTo(b.f);
      if (cmp != 0) return cmp;
      final cy = a.y.compareTo(b.y);
      return cy != 0 ? cy : a.x.compareTo(b.x);
    });
    final gScore = <int, double>{};
    final cameFrom = <int, int>{};
    final closed = <int>{};

    int key(int cx, int cy) => cy * cols + cx;
    double heuristic(int cx, int cy) {
      final dx = (cx - goalCell.$1).abs();
      final dy = (cy - goalCell.$2).abs();
      return sqrt(dx * dx + dy * dy);
    }

    final startKey = key(startCell.$1, startCell.$2);
    final goalKey = key(goalCell.$1, goalCell.$2);
    gScore[startKey] = 0.0;
    open.add(_Node(startCell.$1, startCell.$2, heuristic(startCell.$1, startCell.$2)));

    const dirs = [
      (1, 0, 1.0),
      (-1, 0, 1.0),
      (0, 1, 1.0),
      (0, -1, 1.0),
      (1, 1, 1.414),
      (-1, 1, 1.414),
      (1, -1, 1.414),
      (-1, -1, 1.414),
    ];

    int? reachedKey;
    int bestKey = startKey;
    double bestH = heuristic(startCell.$1, startCell.$2);

    int iterations = 0;
    while (open.isNotEmpty && iterations < 550) {
      iterations++;
      final current = open.first;
      open.remove(current);
      final ck = key(current.x, current.y);
      if (closed.contains(ck)) continue;
      closed.add(ck);

      final hCur = heuristic(current.x, current.y);
      if (hCur < bestH) {
        bestH = hCur;
        bestKey = ck;
      }

      if (ck == goalKey) {
        reachedKey = ck;
        break;
      }

      final curG = gScore[ck] ?? double.infinity;
      for (final d in dirs) {
        final nx = current.x + d.$1;
        final ny = current.y + d.$2;
        if (nx < 3 || nx >= cols - 3 || ny < 4 || ny >= rows - 2) continue;
        final nk = key(nx, ny);
        if (closed.contains(nk)) continue;

        final wx = (nx + 0.5) * cellSize;
        final wy = (ny + 0.5) * cellSize;
        if (nk != goalKey && !isWalkable(wx, wy)) continue;

        final tentativeG = curG + d.$3;
        if (tentativeG < (gScore[nk] ?? double.infinity)) {
          cameFrom[nk] = ck;
          gScore[nk] = tentativeG;
          open.add(_Node(nx, ny, tentativeG + heuristic(nx, ny)));
        }
      }
    }

    final endKey = reachedKey ?? bestKey;
    final rawPts = <Vector2>[];
    int? cur = endKey;
    while (cur != null && cur != startKey) {
      final cx = cur % cols;
      final cy = cur ~/ cols;
      rawPts.add(Vector2((cx + 0.5) * cellSize, (cy + 0.5) * cellSize));
      cur = cameFrom[cur];
    }
    if (rawPts.isEmpty) return [goal];

    final reversed = rawPts.reversed.toList();
    reversed[reversed.length - 1] = goal;

    // String-pulling path smoother so the character walks in clean natural diagonals
    final smoothed = <Vector2>[];
    var anchor = start;
    int idx = 0;
    while (idx < reversed.length) {
      int furthest = idx;
      for (int j = reversed.length - 1; j > idx; j--) {
        if (hasLineOfSight(anchor, reversed[j])) {
          furthest = j;
          break;
        }
      }
      smoothed.add(reversed[furthest]);
      anchor = reversed[furthest];
      idx = furthest + 1;
    }
    return smoothed;
  }

  static (int, int) _toCell(Vector2 p) {
    return (
      (p.x / cellSize).floor().clamp(3, cols - 4),
      (p.y / cellSize).floor().clamp(4, rows - 3),
    );
  }
}

class _Node {
  final int x;
  final int y;
  final double f;
  const _Node(this.x, this.y, this.f);
}
