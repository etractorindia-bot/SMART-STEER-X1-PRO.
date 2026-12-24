import 'package:flutter/material.dart';

import '../cloud/cloud_service.dart';
import '../cloud/firebase_rest.dart';
import '../settings.dart';
import '../storage/offline_store.dart';
import 'privacy_screen.dart';
import 'strings.dart';
import 'theme.dart';
import 'widgets.dart';

/// Cloud account: sign in / register, licence activation, sign out.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _key = TextEditingController();
  final _tractor = TextEditingController(text: 'ROBOTRAC 1');
  bool _register = false;
  bool _hidePassword = true;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _password, _key, _tractor]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guard(Future<void> Function() action, String success) async {
    FocusScope.of(context).unfocus();
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(success)));
    } on CloudException {
      // Shown inline from cloud.lastError.
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([cloud, settings]),
        builder: (context, _) => Scaffold(
          appBar: AppBar(title: Text(tr('X1 PRO Cloud account'))),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    ...switch (cloud.status) {
                    CloudStatus.disabled => [_disabled()],
                    CloudStatus.signedOut => [_signInCard()],
                    CloudStatus.needsLicence => [_profileCard(), const SizedBox(height: 12), _licenceCard()],
                    CloudStatus.ready => [_profileCard(), const SizedBox(height: 12), _activeCard()],
                    },
                    const SizedBox(height: 12),
                    _legalLinks(),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _legalLinks() => Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        children: [
          TextButton(
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => const PrivacyScreen())),
            child: Text(tr('Privacy policy')),
          ),
          if (cloud.signedIn)
            TextButton(
              onPressed: cloud.busy ? null : _confirmDelete,
              style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
              child: Text(tr('Delete account')),
            ),
        ],
      );

  Future<void> _confirmDelete() async {
    final uid = cloud.session!.uid;
    final password = await showDialog<String>(
      context: context,
      builder: (_) => const _DeleteDialog(),
    );
    if (password == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await cloud.deleteAccount(password);
    } on CloudException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      return;
    }
    try {
      await OfflineStore().clearQueue(uid);
    } catch (_) {} // the account is gone; unsent records can never be uploaded
    messenger.showSnackBar(SnackBar(content: Text(tr('Account deleted'))));
  }

  Widget _error() => cloud.lastError == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(cloud.lastError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        );

  Widget _disabled() => const PanelCard(
        child: Text(
          'Cloud sync is not set up in this build.\n\n'
          'Add the Firebase secrets in GitHub (see SETUP.md) and rebuild the '
          'APK. The guidance simulator works fully offline in the meantime.',
        ),
      );

  Widget _signInCard() => PanelCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(_register ? tr('Create account').toUpperCase() : tr('Sign in').toUpperCase()),
            if (_register) ...[
              TextField(controller: _name, decoration: InputDecoration(labelText: tr('Full name'))),
              const SizedBox(height: 10),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: tr('Mobile')),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: InputDecoration(labelText: tr('Email')),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _password,
              obscureText: _hidePassword,
              decoration: InputDecoration(
                labelText: tr('Password'),
                suffixIcon: IconButton(
                  icon: Icon(_hidePassword ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => _hidePassword = !_hidePassword),
                ),
              ),
            ),
            const SizedBox(height: 14),
            _error(),
            FilledButton(
              onPressed: cloud.busy
                  ? null
                  : () => _guard(
                        () => _register
                            ? cloud.register(_name.text, _email.text, _password.text, _phone.text)
                            : cloud.signIn(_email.text, _password.text),
                        'Signed in',
                      ),
              child: Text(cloud.busy
                  ? tr('Please wait…')
                  : _register
                      ? tr('Create account')
                      : tr('Sign in')),
            ),
            TextButton(
              onPressed: () => setState(() => _register = !_register),
              child: Text(_register ? 'I already have an account' : 'New here? Create an account'),
            ),
          ],
        ),
      );

  Widget _profileCard() {
    final p = cloud.profile;
    return PanelCard(
      child: Row(
        children: [
          const CircleAvatar(child: Icon(Icons.person)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p?.name ?? cloud.session?.email ?? '',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Text(cloud.session?.email ?? '', style: const TextStyle(color: Colors.white60)),
                if (p != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: StatusChip(label: p.role.toUpperCase(), color: RtColors.blue),
                  ),
              ],
            ),
          ),
          TextButton(
            onPressed: () async {
              await cloud.signOut();
            },
            child: Text(tr('Sign out')),
          ),
        ],
      ),
    );
  }

  Widget _licenceCard() => PanelCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(tr('ACTIVATE THIS TRACTOR')),
            const Text(
              'Enter the licence key supplied with your X1 PRO kit. '
              'One key works on one tablet.',
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _key,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: tr('Licence key'),
                hintText: 'XXXX-XXXX-XXXX-XXXX',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _tractor,
              decoration: const InputDecoration(labelText: 'Tractor name (shown in fleet view)'),
            ),
            const SizedBox(height: 14),
            _error(),
            FilledButton.icon(
              onPressed: cloud.busy
                  ? null
                  : () => _guard(() => cloud.activateLicence(_key.text, _tractor.text),
                      'Tractor activated — live sync on'),
              icon: const Icon(Icons.key),
              label: Text(cloud.busy ? tr('Please wait…') : tr('Activate')),
            ),
          ],
        ),
      );

  Widget _activeCard() {
    final synced = cloud.lastSync;
    return PanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(tr('THIS TRACTOR')),
          Row(children: [
            const Icon(Icons.agriculture, color: RtColors.ok),
            const SizedBox(width: 8),
            Text(cloud.deviceName.isEmpty ? 'Tractor' : cloud.deviceName,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ]),
          const SizedBox(height: 8),
          Text('Licence ${cloud.licenceKey}', style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()], letterSpacing: 0.5)),
          Text('Device ${cloud.deviceId}', style: const TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 10),
          Text(
            synced == null
                ? 'Live sync is on. Progress is sent every 5 s while a job runs.'
                : 'Last sync ${TimeOfDay.fromDateTime(synced).format(context)}',
            style: const TextStyle(color: Colors.white70),
          ),
          if (cloud.lastError != null) ...[
            const SizedBox(height: 8),
            Text('Last error: ${cloud.lastError}', style: const TextStyle(color: RtColors.amber)),
          ],
        ],
      ),
    );
  }
}

/// Explains what is deleted and asks for the password. Pops with the password.
class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog();

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(tr('Delete account')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(tr('This permanently deletes your login, tractors, saved fields, jobs and '
                  'synced readings. Your licence key stays locked until your dealer resets it. '
                  'Records saved only on this tablet are not deleted.')),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: true,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(labelText: tr('Password')),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Cancel'))),
          FilledButton(
            onPressed: _password.text.isEmpty
                ? null
                : () => Navigator.of(context).pop(_password.text),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: Text(tr('Delete account')),
          ),
        ],
      );
}
