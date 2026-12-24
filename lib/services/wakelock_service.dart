import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Ref-counted wrapper around [WakelockPlus] so overlapping holders (for
/// example, a modal and a theater view during a window resize) never
/// prematurely allow the screen to sleep while another holder is active.
class WakelockService {
  final Future<void> Function(bool enabled) _setEnabled;
  final Set<Object> _holders = {};
  bool _applied = false;
  Future<void> _pending = Future.value();

  WakelockService({Future<void> Function(bool enabled)? setEnabled})
    : _setEnabled = setEnabled ?? _defaultSetEnabled;

  static Future<void> _defaultSetEnabled(bool enabled) {
    return WakelockPlus.toggle(enable: enabled);
  }

  /// Whether at least one holder currently requests keeping the screen awake.
  bool get isHeld => _holders.isNotEmpty;

  /// Requests keeping the screen awake on behalf of [holder].
  void acquire(Object holder) {
    if (_holders.add(holder)) {
      _sync();
    }
  }

  /// Releases [holder]'s request to keep the screen awake.
  void release(Object holder) {
    if (_holders.remove(holder)) {
      _sync();
    }
  }

  void _sync() {
    final desired = _holders.isNotEmpty;
    if (desired == _applied) return;
    _applied = desired;

    // Serialize platform toggles so rapid acquire/release calls never land
    // out of order.
    _pending = _pending.then((_) async {
      try {
        await _setEnabled(desired);
      } catch (e) {
        debugPrint('WakelockService: failed to set enabled=$desired: $e');
        if (_applied == desired) {
          _applied = !desired;
        }
      }
    });
  }
}
