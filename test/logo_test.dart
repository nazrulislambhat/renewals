import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tickpocket/core/brands.dart';
import 'package:tickpocket/core/logo_fit.dart';

/// A [w] x [h] picture of [bg] with a rectangle of [ink] drawn on it.
Uint8List picture(int w, int h, int bg, int ink, List<int> box) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final inside =
          x >= box[0] &&
          x < box[0] + box[2] &&
          y >= box[1] &&
          y < box[1] + box[3];
      final c = inside ? ink : bg;
      final i = (y * w + x) * 4;
      out[i] = c >> 16 & 255;
      out[i + 1] = c >> 8 & 255;
      out[i + 2] = c & 255;
      out[i + 3] = c >> 24 & 255;
    }
  }
  return out;
}

void main() {
  final index = BrandIndex.parse(
    File('assets/logos/brands.tsv').readAsStringSync(),
  );

  test('finds services however they are typed', () {
    String? t(String s) => index.match(s)?.title;
    expect(t('netflix premium'), 'Netflix');
    expect(t('Netflix for mum'), 'Netflix');
    expect(t('YouTube Premium'), 'YouTube');
    expect(t('ChatGPT Plus'), 'OpenAI');
    expect(t('Disney+ Hotstar'), 'JioHotstar');
    expect(t('Jio recharge'), 'Jio');
  });

  test('everyday bills never get a random logo', () {
    for (final s in [
      'Rent', 'Passport', 'Car insurance', 'Wifi', 'Electricity bill', //
      'School fees', 'Steam cleaning', 'Gym', 'Birthday', 'Milk',
    ]) {
      expect(index.match(s), null);
    }
  });

  test('every full-colour logo has its picture', () {
    for (final line in File('assets/logos/brands.tsv').readAsLinesSync()) {
      final c = line.split('\t');
      if (c.first == 'c' &&
          !File('assets/logos/color/${c[1]}.png').existsSync()) {
        throw StateError('Missing picture for ${c[1]}');
      }
    }
  });

  test('website addresses', () {
    expect(parseDomain('https://www.Foo.com/a?b'), 'foo.com');
    expect(parseDomain('127.0.0.1'), null);
    expect(parseDomain('localhost'), null);
  });

  test('trims a plain border and keeps its colour', () {
    final f = LogoFit.of(
      picture(200, 100, 0xFF2563EB, 0xFFFFFFFF, [80, 30, 40, 40]),
      200,
      100,
    );
    expect([f.left, f.top, f.width, f.height], [80, 30, 40, 40]);
    expect(f.background, 0xFF2563EB);
    expect(f.scale, 0.72);
  });

  test('white artwork with no background gets a dark tile', () {
    final f = LogoFit.of(
      picture(100, 100, 0x00000000, 0xFFFFFFFF, [10, 40, 80, 20]),
      100,
      100,
    );
    expect(f.background, 0xFF111113);
    expect(f.scale, 0.86);
  });

  test('a finished app icon fills the tile', () {
    final icon = picture(100, 100, 0xFFDC2626, 0xFFFFFFFF, [30, 30, 40, 40]);
    for (final i in [0, 99, 9900, 9999]) {
      icon[i * 4 + 3] = 0; // rounded corners
    }
    final f = LogoFit.of(icon, 100, 100);
    expect(f.background, 0xFFDC2626);
    expect(f.scale, 1);
  });

  test('a photo is cropped to its middle', () {
    final photo = picture(300, 100, 0xFF000000, 0xFFFFFFFF, [150, 0, 150, 100]);
    final f = LogoFit.of(photo, 300, 100);
    expect([f.left, f.top, f.width, f.height], [100, 0, 100, 100]);
    expect(f.scale, 1);
  });
}
