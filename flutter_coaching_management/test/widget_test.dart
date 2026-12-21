import 'package:fairyland_coaching_management/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('money formats rupees', () {
    expect(money(499), '₹499');
  });

  test('role labels match the four logins', () {
    expect(roleLabel('SUPER_ADMIN'), 'Super Admin');
    expect(roleLabel('ADMIN'), 'Admin');
    expect(roleLabel('TEACHER'), 'Teacher');
    expect(roleLabel('STUDENT'), 'Student');
  });
}
