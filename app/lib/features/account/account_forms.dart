import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/phone.dart';
import '../../domain/models.dart';
import '../../l10n/errors.dart';
import '../../l10n/l10n.dart';
import '../../state/providers.dart';
import '../../theme/theme.dart';
import '../../ui/button.dart';
import '../../ui/field.dart';

/// Profil düzenleme formu (ad, telefon, WhatsApp). Telefon alanları uluslararası
/// biçimde doğrulanır ve `+584141234567` biçiminde kaydedilir; boş bırakılabilir.
class ProfileForm extends ConsumerStatefulWidget {
  const ProfileForm({super.key, required this.account, required this.onDone});
  final Account account;
  final VoidCallback onDone;

  @override
  ConsumerState<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<ProfileForm> {
  late final _name = TextEditingController(text: widget.account.fullName);
  late final _phone = TextEditingController(text: widget.account.phone ?? '');
  late final _whatsapp = TextEditingController(text: widget.account.whatsapp ?? '');
  bool _submitted = false;
  bool _busy = false;
  Object? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _whatsapp.dispose();
    super.dispose();
  }

  String? _phoneError(L10n l, String text) {
    final r = checkPhone(text);
    return r.ok ? null : l.acctPhoneProblem(r.problem!.name);
  }

  Future<void> _save() async {
    final l = context.l;
    if (_busy) return; // Enter / ikinci tetikleme tek istek
    setState(() => _submitted = true);
    final phone = checkPhone(_phone.text);
    final wa = checkPhone(_whatsapp.text);
    if (_name.text.trim().isEmpty || !phone.ok || !wa.ok) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(profileRepositoryProvider)
          .updateProfile(fullName: _name.text.trim(), phone: phone.normalized, whatsapp: wa.normalized);
      messenger?.showSnackBar(SnackBar(content: Text(l.acctSaved)));
      // Pencere kayıt sürerken kapatıldıysa onDone alttaki rotayı kapatırdı.
      if (!mounted) return;
      widget.onDone();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TField(
          label: l.acctFullName,
          controller: _name,
          autofillHints: const [AutofillHints.name],
          errorText: _submitted && _name.text.trim().isEmpty ? l.acctNameRequired : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TField(
          label: l.acctPhone,
          controller: _phone,
          hint: l.acctPhoneHint,
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumber],
          errorText: _submitted ? _phoneError(l, _phone.text) : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TField(
          label: l.acctWhatsapp,
          controller: _whatsapp,
          hint: l.acctPhoneHint,
          keyboardType: TextInputType.phone,
          errorText: _submitted ? _phoneError(l, _whatsapp.text) : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 6),
        Text(l.acctPhoneHelp, style: context.t.small.copyWith(color: c.ink3)),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(describeError(l, _error!), style: context.t.data.copyWith(color: c.signal)),
        ],
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: TButton(label: l.acctSave, loading: _busy, onPressed: _save),
        ),
      ],
    );
  }
}

/// Şifre değiştirme: yeni şifre iki kez, en az 8 karakter.
class PasswordForm extends ConsumerStatefulWidget {
  const PasswordForm({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  ConsumerState<PasswordForm> createState() => _PasswordFormState();
}

class _PasswordFormState extends ConsumerState<PasswordForm> {
  final _a = TextEditingController();
  final _b = TextEditingController();
  bool _submitted = false;
  bool _busy = false;
  Object? _error;

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l = context.l;
    if (_busy) return; // Enter ile ikinci gönderim olmasın
    setState(() => _submitted = true);
    if (_a.text.length < 8 || _a.text != _b.text) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(profileRepositoryProvider).changePassword(_a.text);
      messenger?.showSnackBar(SnackBar(content: Text(l.acctPasswordChanged)));
      if (!mounted) return;
      widget.onDone();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TField(
          label: l.acctNewPassword,
          controller: _a,
          obscure: true,
          autofillHints: const [AutofillHints.newPassword],
          errorText: _submitted && _a.text.length < 8 ? l.acctPasswordShort : null,
          onChanged: (_) => setState(() => _error = null),
        ),
        const SizedBox(height: 12),
        TField(
          label: l.acctRepeatPassword,
          controller: _b,
          obscure: true,
          errorText: _submitted && _a.text.length >= 8 && _a.text != _b.text ? l.acctPasswordMismatch : null,
          onChanged: (_) => setState(() => _error = null),
          onSubmitted: (_) => unawaited(_save()),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(describeError(l, _error!), style: context.t.data.copyWith(color: c.signal)),
        ],
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: TButton(label: l.acctChangePassword, loading: _busy, onPressed: _save),
        ),
      ],
    );
  }
}
