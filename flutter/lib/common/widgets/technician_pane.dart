import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/widgets/login.dart';
import 'package:get/get.dart';

/// Bottom of the technician program's left pane: who is signed in, and the settings.
class TechnicianPane extends StatelessWidget {
  final VoidCallback onSettings;

  const TechnicianPane({Key? key, required this.onSettings}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Divider(height: 1),
        const SizedBox(height: 8),
        Obx(() => gFFI.userModel.isLogin
            ? Row(
                children: [
                  const Icon(Icons.account_circle, size: 20)
                      .marginOnly(left: 8, right: 8),
                  Expanded(
                    child: Text(
                      gFFI.userModel.displayNameOrUserName,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.logout, size: 18),
                    tooltip: translate('Logout'),
                    onPressed: logOutConfirmDialog,
                  ),
                ],
              )
            : ElevatedButton(
                onPressed: loginDialog,
                child: Text(translate('Login')),
              )),
        const SizedBox(height: 4),
        TextButton.icon(
          style: TextButton.styleFrom(alignment: Alignment.centerLeft),
          icon: const Icon(Icons.settings, size: 20),
          label: Text(translate('Settings')),
          onPressed: onSettings,
        ),
      ],
    );
  }
}

/// Shown in place of the customer list until the technician signs in.
class TechnicianLoginPrompt extends StatelessWidget {
  const TechnicianLoginPrompt({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.people_alt_outlined,
                size: 48, color: MyTheme.accent),
            const SizedBox(height: 12),
            Text(
              translate('Sign in to see your customers'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: loginDialog,
              child: Text(translate('Login')),
            ),
          ],
        ),
      ),
    );
  }
}
