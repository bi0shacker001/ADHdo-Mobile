import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:vikunja_logic/vikunja_logic.dart' show filterLocation;
import 'package:vikunja_mobile/core/filters/filter_zone.dart'
    show ensureTimeZones;
import 'package:vikunja_mobile/core/platform/device_channel.dart';

final _log = Logger('DeviceTimeZone');

/// The device's own IANA zone, read when asked: the system's identifier on
/// Android (`TimeZone.getDefault`) and iOS (`TimeZone.current`) through the
/// device channel, `TZ` where it names a zone (desktops, tests). Null when
/// the system names none the bundled database knows (Android's `GMT+01:00`
/// style): never a zone matched from offsets, which only guesses.
typedef DeviceTimeZoneReader = Future<tz.Location?> Function();

final deviceTimeZoneReaderProvider = Provider<DeviceTimeZoneReader>(
  (ref) => readDeviceTimeZone,
);

Future<tz.Location?> readDeviceTimeZone({
  MethodChannel channel = deviceChannel,
  bool? mobile,
  String? environmentZone,
}) async {
  ensureTimeZones();
  String? name;
  if (mobile ?? (Platform.isAndroid || Platform.isIOS)) {
    try {
      name = await channel.invokeMethod<String>('timeZoneId');
    } on Object catch (error) {
      _log.info('No device time zone: ${error.runtimeType}');
      return null;
    }
  } else {
    name = environmentZone ?? Platform.environment['TZ'];
  }
  final trimmed = name?.trim() ?? '';
  return trimmed.isEmpty ? null : filterLocation(trimmed);
}
