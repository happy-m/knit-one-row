import 'package:flutter_test/flutter_test.dart';
import 'package:knit_one_row/widgets/auth_parts.dart';

void main() {
  test('새 비밀번호 규칙: 8자 이상, 영문과 숫자, 두 칸 같게', () {
    expect(checkNewPassword('abc12345', 'abc12345'), isNull);
    expect(checkNewPassword('abc1234', 'abc1234'), isNotNull); // 7자
    expect(checkNewPassword('abcdefgh', 'abcdefgh'), isNotNull); // 숫자 없음
    expect(checkNewPassword('12345678', '12345678'), isNotNull); // 영문 없음
    expect(checkNewPassword('abc12345', 'abc12346'), isNotNull); // 다름
  });

  test('이메일과 코드', () {
    expect(checkEmail(' a@b.co '), isNull);
    expect(checkEmail('ab.co'), isNotNull);
    expect(checkCode('123456'), isNull);
    expect(checkCode('12345'), isNotNull);
    expect(checkCode('12a456'), isNotNull);
  });
}
