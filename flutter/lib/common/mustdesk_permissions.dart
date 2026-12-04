/// MustDesk: per-technician permissions, set in the panel and enforced by the technician
/// program. The panel sends the denied actions with the user info; these keys match it.
const kMustDeskFile = 'file';
const kMustDeskCamera = 'camera';
const kMustDeskTerminal = 'terminal';
const kMustDeskTunnel = 'tunnel';
const kMustDeskRestart = 'restart';
const kMustDeskBlockInput = 'block_input';

const kMustDeskAllActions = [
  kMustDeskFile,
  kMustDeskCamera,
  kMustDeskTerminal,
  kMustDeskTunnel,
  kMustDeskRestart,
  kMustDeskBlockInput,
];

/// The panel's default for a user it reports no restrictions for.
const kMustDeskDefaultDenied = [kMustDeskCamera, kMustDeskTerminal, kMustDeskTunnel];

/// The actions denied for the stored panel answer [stored] (a JSON list, or empty when the
/// panel sent none). Without a login nothing is known, so every gated action is denied.
List<String> mustdeskDeniedActions(
    {required bool loggedIn, required List<String>? stored}) {
  if (!loggedIn) return kMustDeskAllActions;
  return stored ?? kMustDeskDefaultDenied;
}

/// The denied actions in the panel's user `info`, or null when it sent none (an older panel).
List<String>? mustdeskDeniedFromInfo(dynamic info) {
  final denied = info is Map ? info['mustdesk_denied'] : null;
  if (denied is! List) return null;
  return denied.map((e) => e.toString()).toList();
}

/// The permission a connection of this kind needs, or null for a plain remote session.
String? mustdeskConnectPermission(
    {bool isFileTransfer = false,
    bool isViewCamera = false,
    bool isTerminal = false,
    bool isTcpTunneling = false,
    bool isRDP = false}) {
  if (isFileTransfer) return kMustDeskFile;
  if (isViewCamera) return kMustDeskCamera;
  if (isTerminal) return kMustDeskTerminal;
  if (isTcpTunneling || isRDP) return kMustDeskTunnel;
  return null;
}
