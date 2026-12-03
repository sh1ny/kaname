import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/shell/logic/palette_matcher.dart';

PaletteCandidate<String> _c(
  String name, {
  String? area,
  List<String> synonyms = const [],
}) => PaletteCandidate(name: name, value: name, area: area, synonyms: synonyms);

final _all = [
  _c('Use dark theme', synonyms: ['appearance']),
  _c('Use light theme', synonyms: ['appearance']),
  _c('Follow the system theme', synonyms: ['appearance']),
  _c('Settings', area: 'Settings'),
  _c('Licences', area: 'Settings'),
  _c('Game data change report', area: 'Settings'),
  _c('Sign in'),
];

void main() {
  test('words match in any order', () {
    expect(matchPalette('theme light', _all), ['Use light theme']);
    expect(matchPalette('LIGHT Theme', _all), ['Use light theme']);
    expect(matchPalette('use them', _all), [
      'Use dark theme',
      'Use light theme',
    ]);
  });

  test('name matches come before area matches', () {
    expect(matchPalette('set', _all), [
      'Settings',
      'Game data change report',
      'Licences',
    ]);
  });

  test('matches are ordered by where in the name a word starts, then by '
      'name', () {
    expect(matchPalette('theme', _all), [
      'Use dark theme',
      'Use light theme',
      'Follow the system theme',
    ]);
    expect(matchPalette('appear', _all), [
      'Follow the system theme',
      'Use dark theme',
      'Use light theme',
    ]);
  });

  test('a word inside another word does not match', () {
    expect(matchPalette('heme', _all), isEmpty);
    expect(matchPalette('ettings', _all), isEmpty);
  });

  test('every query word must match', () {
    expect(matchPalette('dark light', _all), isEmpty);
    expect(matchPalette('settings licen', _all), ['Licences']);
  });

  test('a blank query matches nothing', () {
    expect(matchPalette('', _all), isEmpty);
    expect(matchPalette('   ', _all), isEmpty);
  });
}
