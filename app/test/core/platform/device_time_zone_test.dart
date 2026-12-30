import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_mobile/core/platform/device_time_zone.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test/device');

  void answer(Future<Object?> Function(MethodCall call) handler) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, handler);
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
  }

  test('a mobile device names its zone through the channel', () async {
    answer((call) async {
      expect(call.method, 'timeZoneId');
      return 'Europe/Berlin';
    });

    final zone = await readDeviceTimeZone(channel: channel, mobile: true);

    expect(zone?.name, 'Europe/Berlin');
  });

  test(
    'an identifier the zone database lacks is unavailable, not guessed',
    () async {
      for (final name in ['GMT+01:00', '', '  ', 'Not/AZone']) {
        answer((call) async => name);
        expect(
          await readDeviceTimeZone(channel: channel, mobile: true),
          isNull,
          reason: name,
        );
      }
    },
  );

  test('a missing or failing channel is unavailable', () async {
    answer((call) async => null);
    expect(await readDeviceTimeZone(channel: channel, mobile: true), isNull);

    answer((call) async => throw PlatformException(code: 'unavailable'));
    expect(await readDeviceTimeZone(channel: channel, mobile: true), isNull);

    answer((call) async => throw MissingPluginException());
    expect(await readDeviceTimeZone(channel: channel, mobile: true), isNull);
  });

  test('elsewhere only a TZ that names a zone counts', () async {
    expect(
      (await readDeviceTimeZone(
        mobile: false,
        environmentZone: 'Asia/Tokyo',
      ))?.name,
      'Asia/Tokyo',
    );
    expect(
      await readDeviceTimeZone(mobile: false, environmentZone: 'CET-1CEST'),
      isNull,
    );
  });
}
