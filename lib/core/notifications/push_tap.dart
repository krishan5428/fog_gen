import 'package:flutter/foundation.dart';

import '../data/pojo/panel_data.dart';

/// A tapped push notification waiting to be opened.
///
/// [FogShieldApp] records the tap (app open, in the background, or closed).
/// Home opens it once its panel list is loaded, so a tap that started the app
/// waits through splash and login.
class PushTap {
  PushTap._();

  static String? _panelId;

  /// Bumped on every [record], so Home hears a second tap on the same panel.
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  /// Remembers the tapped push's panel (`panel_id` = panel account number;
  /// '' when the push names no panel).
  static void record(Map<String, dynamic> data) {
    _panelId = data['panel_id']?.toString().trim() ?? '';
    changes.value++;
  }

  /// The waiting tap's panel id (kept); null if nothing is waiting.
  static String? get pending => _panelId;

  /// The waiting tap's panel id, and forgets it; null if nothing is waiting.
  static String? take() {
    final id = _panelId;
    _panelId = null;
    return id;
  }

  /// The panel in [panels] with account number [panelId], or null.
  static PanelData? find(String panelId, List<PanelData> panels) {
    if (panelId.isEmpty) return null;
    for (final p in panels) {
      if (p.pnlAccNo == panelId) return p;
    }
    return null;
  }

  @visibleForTesting
  static void reset() => _panelId = null;
}
