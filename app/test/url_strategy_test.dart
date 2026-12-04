import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:kaname_app/url_strategy.dart';

void main() {
  test('the strategy factory asks for includeHash true', () {
    bool? includeHash;
    kanameUrlStrategy(
      create: (location, hash) {
        includeHash = hash;
        return const PathUrlStrategy();
      },
    );
    expect(includeHash, isTrue);
  });
}
