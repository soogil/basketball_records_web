import 'package:flutter_test/flutter_test.dart';
import 'package:iggys_point/core/util/hangul_search.dart';

void main() {
  test('초성·완성 글자·혼합 검색이 이름에 일치한다', () {
    for (final query in ['', 'ㄱㄷㅎ', 'ㄷㅎ', '강ㄷ', '대헌', '강대헌', 'ㄱ대ㅎ', 'ㄱ ㄷ']) {
      expect(matchesHangulQuery('강대헌', query), isTrue, reason: query);
    }
  });

  test('순서가 다르거나 없는 초성은 일치하지 않는다', () {
    for (final query in ['ㄷㄱ', 'ㄱㅎ', 'ㅂ', '강대헌이', 'ㄲ']) {
      expect(matchesHangulQuery('강대헌', query), isFalse, reason: query);
    }
  });

  test('된소리 초성과 영문 대소문자를 구분해 처리한다', () {
    expect(matchesHangulQuery('김꽃님', 'ㄲ'), isTrue);
    expect(matchesHangulQuery('김꽃님', 'ㄱㄲㄴ'), isTrue);
    expect(matchesHangulQuery('Alice', 'li'), isTrue);
    expect(matchesHangulQuery('Alice', 'AL'), isTrue);
  });
}
