/// 한글 초성 검색.
///
/// 검색어의 각 글자는 이름의 연속된 글자와 차례로 비교한다.
/// 검색어 글자가 초성(ㄱ~ㅎ)이면 이름 글자의 초성과, 아니면 글자 자체와 비교하므로
/// "ㄱㄷㅎ", "강ㄷ", "대헌"이 모두 "강대헌"에 일치한다.
bool matchesHangulQuery(String name, String query) {
  final target = name.toLowerCase().runes.toList();
  final pattern = query.replaceAll(' ', '').toLowerCase().runes.toList();
  if (pattern.isEmpty) return true;

  for (var start = 0; start + pattern.length <= target.length; start++) {
    var matched = true;
    for (var i = 0; i < pattern.length; i++) {
      if (!_matchesRune(target[start + i], pattern[i])) {
        matched = false;
        break;
      }
    }
    if (matched) return true;
  }
  return false;
}

const _initialConsonants = [
  'ㄱ', 'ㄲ', 'ㄴ', 'ㄷ', 'ㄸ', 'ㄹ', 'ㅁ', 'ㅂ', 'ㅃ', 'ㅅ', //
  'ㅆ', 'ㅇ', 'ㅈ', 'ㅉ', 'ㅊ', 'ㅋ', 'ㅌ', 'ㅍ', 'ㅎ',
];
final _initialConsonantRunes = {
  for (final consonant in _initialConsonants) consonant.runes.first,
};

const _syllableStart = 0xAC00;
const _syllableEnd = 0xD7A3;
const _syllablesPerInitial = 21 * 28;

bool _matchesRune(int nameRune, int queryRune) {
  if (nameRune == queryRune) return true;
  if (!_initialConsonantRunes.contains(queryRune)) return false;
  if (nameRune < _syllableStart || nameRune > _syllableEnd) return false;
  final initial =
      _initialConsonants[(nameRune - _syllableStart) ~/ _syllablesPerInitial];
  return initial.runes.first == queryRune;
}
