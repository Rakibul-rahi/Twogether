import 'dart:math';

/// The line shown when a partner sends love. Always names the partner, varies at random, and
/// never repeats the previous line twice in a row.
class LoveMessages {
  LoveMessages([Random? random]) : _random = random ?? Random();

  final Random _random;
  int? _last;

  static const templates = [
    '{name} misses you',
    '{name} is thinking of you',
    '{name} sends you a big hug',
    '{name} wishes you were here',
    'A little love from {name}',
    '{name} can\'t stop thinking about you',
    '{name} is smiling because of you',
    'Someone misses you… it\'s {name}',
    '{name} just sent you a heartbeat',
    '{name} is holding you close, from far away',
  ];

  String next(String name) {
    var i = _random.nextInt(templates.length);
    if (i == _last) i = (i + 1 + _random.nextInt(templates.length - 1)) % templates.length;
    _last = i;
    return templates[i].replaceAll('{name}', name);
  }
}
