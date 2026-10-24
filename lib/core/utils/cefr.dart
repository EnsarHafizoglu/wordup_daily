const cefrLevels = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];

int cefrRank(String level) {
  final index = cefrLevels.indexOf(level.toUpperCase());
  return index < 0 ? 0 : index;
}

bool isLevelAtOrBelow(String itemLevel, String userLevel) {
  return cefrRank(itemLevel) <= cefrRank(userLevel);
}
