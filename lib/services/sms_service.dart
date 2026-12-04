import 'package:flutter/services.dart';

class RawSms {
  const RawSms(this.body, this.date);
  final String body;
  final DateTime date;
}

/// Talks to the small piece of Android code in MainActivity.kt that reads
/// the SMS inbox. Only messages whose sender contains MPESA are returned.
class SmsService {
  static const MethodChannel _channel = MethodChannel('kadiri/sms');

  Future<bool> hasPermission() async {
    try {
      return (await _channel.invokeMethod<bool>('hasPermission')) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<bool> requestPermission() async {
    try {
      return (await _channel.invokeMethod<bool>('requestPermission')) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<List<RawSms>> readMpesa({required DateTime since}) async {
    try {
      final result = await _channel.invokeMethod<List<dynamic>>(
        'readMpesa',
        {'since': since.millisecondsSinceEpoch},
      );
      final out = <RawSms>[];
      for (final item in result ?? const <dynamic>[]) {
        if (item is Map) {
          final body = item['body'];
          final date = item['date'];
          if (body is String && date is num) {
            out.add(RawSms(body, DateTime.fromMillisecondsSinceEpoch(date.toInt())));
          }
        }
      }
      return out;
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }
}
