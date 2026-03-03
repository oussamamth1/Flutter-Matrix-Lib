import 'package:flutter/foundation.dart';

/// Internal log helper for zt_lib_chat.
///
/// Only prints in debug mode. Prefixed with [zt_lib_chat] so logs are
/// easy to grep in a busy console.
void chatLog(String message) {
  if (kDebugMode) {
    // ignore: avoid_print
    print('[zt_lib_chat] $message');
  }
}
