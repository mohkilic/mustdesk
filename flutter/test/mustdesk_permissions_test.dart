import 'package:flutter_hbb/common/mustdesk_permissions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the panel\'s denied actions are read from the user info', () {
    expect(
        mustdeskDeniedFromInfo({
          'mustdesk_denied': ['camera', 'file']
        }),
        ['camera', 'file']);
    expect(mustdeskDeniedFromInfo({'mustdesk_denied': []}), isEmpty);
    expect(mustdeskDeniedFromInfo({}), isNull);
    expect(mustdeskDeniedFromInfo(null), isNull);
  });

  test('a technician gets what the panel allows, nothing without a login', () {
    expect(mustdeskDeniedActions(loggedIn: true, stored: ['camera']),
        ['camera']);
    expect(mustdeskDeniedActions(loggedIn: true, stored: null),
        kMustDeskDefaultDenied);
    expect(mustdeskDeniedActions(loggedIn: false, stored: []),
        kMustDeskAllActions);
  });

  test('each connection kind needs its own permission', () {
    expect(mustdeskConnectPermission(), isNull);
    expect(mustdeskConnectPermission(isFileTransfer: true), kMustDeskFile);
    expect(mustdeskConnectPermission(isViewCamera: true), kMustDeskCamera);
    expect(mustdeskConnectPermission(isTerminal: true), kMustDeskTerminal);
    expect(mustdeskConnectPermission(isRDP: true), kMustDeskTunnel);
  });
}
