import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class PermissionService {
  static const _channel = MethodChannel('com.fleond.retrotape/permissions');

  bool get isAndroid => !kIsWeb && Platform.isAndroid;

  Future<bool> requestNotificationPermission() async {
    if (!isAndroid) return true;
    try {
      final granted =
          await _channel.invokeMethod<bool>('requestNotificationPermission');
      return granted ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<bool> requestAudioPermission() async {
    if (!isAndroid) return true;
    try {
      final granted =
          await _channel.invokeMethod<bool>('requestAudioPermission');
      return granted ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<bool> hasAllFilesAccess() async {
    if (!isAndroid) return true;
    try {
      final granted = await _channel.invokeMethod<bool>('hasAllFilesAccess');
      return granted ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<bool> requestAllFilesAccess() async {
    if (!isAndroid) return true;
    try {
      final opened = await _channel.invokeMethod<bool>('requestAllFilesAccess');
      return opened ?? false;
    } catch (_) {
      return false;
    }
  }
}
