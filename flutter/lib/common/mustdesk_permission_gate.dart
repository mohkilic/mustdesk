import 'dart:convert';

import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/mustdesk_permissions.dart';
import 'package:flutter_hbb/models/platform_model.dart';

export 'package:flutter_hbb/common/mustdesk_permissions.dart';

// Kept in the local options, so every window (each session runs in its own) reads the
// same answer the main window stored at login.
const _kDeniedOption = 'mustdesk-denied';

/// Stores the denied actions from the panel's user info; null when the panel sent none.
void mustdeskStoreDenied(List<String>? denied) {
  bind.mainSetLocalOption(
      key: _kDeniedOption, value: denied == null ? '' : jsonEncode(denied));
}

List<String>? _storedDenied() {
  final stored = bind.mainGetLocalOption(key: _kDeniedOption);
  if (stored.isEmpty) return null;
  try {
    return (jsonDecode(stored) as List).map((e) => e.toString()).toList();
  } catch (_) {
    return null;
  }
}

/// Only the technician program is restricted; other builds allow everything.
bool mustdeskAllowed(String action) {
  if (!bind.isOutgoingOnly()) return true;
  return !mustdeskDeniedActions(
          loggedIn: bind.mainGetLocalOption(key: 'access_token').isNotEmpty,
          stored: _storedDenied())
      .contains(action);
}

bool mustdeskConnectAllowed(
    {bool isFileTransfer = false,
    bool isViewCamera = false,
    bool isTerminal = false,
    bool isTcpTunneling = false,
    bool isRDP = false}) {
  final action = mustdeskConnectPermission(
      isFileTransfer: isFileTransfer,
      isViewCamera: isViewCamera,
      isTerminal: isTerminal,
      isTcpTunneling: isTcpTunneling,
      isRDP: isRDP);
  return action == null || mustdeskAllowed(action);
}

/// True, with a notice, when the technician has no permission for this connection.
bool mustdeskRefuseConnect(
    {bool isFileTransfer = false,
    bool isViewCamera = false,
    bool isTerminal = false,
    bool isTcpTunneling = false,
    bool isRDP = false}) {
  if (mustdeskConnectAllowed(
      isFileTransfer: isFileTransfer,
      isViewCamera: isViewCamera,
      isTerminal: isTerminal,
      isTcpTunneling: isTcpTunneling,
      isRDP: isRDP)) {
    return false;
  }
  showToast('Bu işlem için yetkiniz yok. Yöneticinizle görüşün.');
  return true;
}
