import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/breakpoints.dart';
import '../../domain/models.dart';
import '../../l10n/errors.dart';
import '../../l10n/l10n.dart';
import '../../state/providers.dart';
import '../../theme/theme.dart';
import '../../ui/basics.dart';
import '../../ui/button.dart';
import '../../ui/field.dart';
import '../../ui/pressable.dart';
import '../../ui/signature/rfq_row.dart';
import '../../ui/signature/tag_shape.dart';
import 'regions.dart';

/// Kimlik ekranlarının ortak çerçevesi: `ground` zemin, ortada 440 dp form.
/// Geniş ekranda yanda pazarın somut bilgileri (ürün sayısı, kur, son talepler) — süs değil.
class AuthLayout extends ConsumerWidget {
  const AuthLayout({super.key, required this.title, required this.lead, required this.child});
  final String title;
  final String lead;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final wide = LayoutSize.of(context) != LayoutSize.compact;
    final form = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Align(alignment: Alignment.centerLeft, child: Logo(height: 22)),
          const SizedBox(height: 28),
          Text(title, style: t.display.copyWith(color: c.ink, fontSize: 26)),
          const SizedBox(height: 6),
          Text(lead, style: t.body.copyWith(color: c.ink2)),
          const SizedBox(height: 22),
          TCard(padding: const EdgeInsets.all(20), child: child),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: TLink(label: l.authBrowse, onTap: () => context.go('/')),
          ),
        ],
      ),
    );
    final showMarket = MediaQuery.sizeOf(context).width >= 980;
    return Scaffold(
      backgroundColor: c.ground,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: wide ? 32 : 16, vertical: 24),
            child: showMarket
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 440, child: form),
                      const SizedBox(width: 56),
                      const SizedBox(width: 380, child: _MarketNow()),
                    ],
                  )
                : form,
          ),
        ),
      ),
    );
  }
}

String? _validEmail(String s) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s.trim()) ? s.trim() : null;

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key, this.from});

  /// Girişten sonra dönülecek yol.
  final String? from;

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final l = context.l;
    final email = _validEmail(_email.text);
    if (email == null || _password.text.length < 6) {
      setState(() => _error = l.authInvalidForm);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).signIn(email: email, password: _password.text);
      // Yönlendirme yönlendiricide (oturum değişince `de` yoluna).
    } catch (e) {
      if (mounted) setState(() => _error = describeError(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final from = widget.from;
    return AuthLayout(
      title: l.authSignInTitle,
      lead: l.authSignInLead,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TField(
              label: l.authEmail,
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
            ),
            const SizedBox(height: 12),
            TField(
              label: l.authPassword,
              controller: _password,
              obscure: true,
              autofillHints: const [AutofillHints.password],
              onSubmitted: (_) => _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: context.t.data.copyWith(color: c.signal)),
            ],
            const SizedBox(height: 16),
            TButton(label: l.authSignIn, expand: true, loading: _busy, onPressed: _submit),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(l.authNoAccount, style: context.t.data.copyWith(color: c.ink2)),
                const SizedBox(width: 6),
                TLink(
                  label: l.authCreateAccount,
                  onTap: () => context.go(from == null ? '/registro' : '/registro?de=${Uri.encodeComponent(from)}'),
                ),
              ],
            ),
            if (kDebugMode && !ref.watch(backendProvider).isDemo) ...[
              const SizedBox(height: 10),
              Text(
                '${l.authDemoAccounts}: comprador@trato.test · proveedor@trato.test',
                style: context.t.small.copyWith(color: c.ink3),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key, this.from});
  final String? from;

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

/// Kayıtta seçilen hesap türü, kayıt tamamlama formuna taşınır.
final pendingRoleProvider = NotifierProvider<_PendingRole, AccountRole>(_PendingRole.new);

class _PendingRole extends Notifier<AccountRole> {
  @override
  AccountRole build() => AccountRole.buyer;
  void set(AccountRole r) => state = r;
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return; // Enter + düğme: çift kayıt isteği olmasın
    final l = context.l;
    final email = _validEmail(_email.text);
    // Şifre değiştirmeyle aynı alt sınır (account_forms: 8).
    if (email == null || _password.text.length < 8) {
      setState(() => _error = l.authSignUpInvalidForm);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).signUp(email: email, password: _password.text);
    } catch (e) {
      if (mounted) setState(() => _error = describeError(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final role = ref.watch(pendingRoleProvider);
    return AuthLayout(
      title: l.authSignUpTitle,
      lead: l.authSignUpLead,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.authAccountType, style: context.t.label.copyWith(color: c.ink2)),
          const SizedBox(height: 6),
          RoleOption(
            selected: role == AccountRole.buyer,
            title: l.authBuyerOption,
            hint: l.authBuyerHint,
            onTap: () => ref.read(pendingRoleProvider.notifier).set(AccountRole.buyer),
          ),
          const SizedBox(height: 6),
          RoleOption(
            selected: role == AccountRole.supplier,
            title: l.authSupplierOption,
            hint: l.authSupplierHint,
            onTap: () => ref.read(pendingRoleProvider.notifier).set(AccountRole.supplier),
          ),
          const SizedBox(height: 16),
          TField(
            label: l.authEmail,
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
          ),
          const SizedBox(height: 12),
          TField(
            label: l.authPassword,
            hint: l.authPasswordHint,
            controller: _password,
            obscure: true,
            autofillHints: const [AutofillHints.newPassword],
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: context.t.data.copyWith(color: c.signal)),
          ],
          const SizedBox(height: 16),
          TButton(label: l.authCreateAccount, expand: true, loading: _busy, onPressed: _submit),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(l.authHaveAccount, style: context.t.data.copyWith(color: c.ink2)),
              const SizedBox(width: 6),
              TLink(label: l.authSignIn, onTap: () => context.go('/entrar')),
            ],
          ),
        ],
      ),
    );
  }
}

/// Hesap türü seçeneği: dikdörtgen, seçiliyken `sea` çerçeve + kare işaret.
class RoleOption extends StatelessWidget {
  const RoleOption({super.key, required this.selected, required this.title, required this.hint, required this.onTap});
  final bool selected;
  final String title;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Pressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: title,
      builder: (context, s) => FocusRing(
        visible: s.focused,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: selected ? c.seaWash : (s.hovered ? c.hover : c.paper),
            borderRadius: Shape.r4,
            border: Border.all(color: selected ? c.sea : c.line, width: selected ? 1.5 : 1),
          ),
          child: Row(
            children: [
              Container(
                width: 16,
                height: 16,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: Shape.r2,
                  border: Border.all(color: selected ? c.sea : c.lineStrong, width: 1.5),
                ),
                child: selected ? Container(width: 8, height: 8, color: c.sea) : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.t.subheading.copyWith(color: c.ink)),
                    Text(hint, style: context.t.data.copyWith(color: c.ink2)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _name = TextEditingController();
  final _company = TextEditingController();
  final _city = TextEditingController();
  final _phone = TextEditingController();
  String? _region;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _company.dispose();
    _city.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit(AccountRole role) async {
    if (_busy) return;
    final l = context.l;
    if (_name.text.trim().length < 2 || _company.text.trim().length < 2) {
      setState(() => _error = l.authOnboardingInvalid);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .completeOnboarding(
            role: role,
            fullName: _name.text,
            companyName: _company.text,
            region: _region,
            city: _city.text.trim().isEmpty ? null : _city.text.trim(),
            phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
            locale: context.lang,
          );
    } catch (e) {
      if (mounted) setState(() => _error = describeError(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final role = ref.watch(pendingRoleProvider);
    final supplier = role == AccountRole.supplier;
    final regions = supplier ? turkeyProvinces : venezuelaStates;
    final email = ref.watch(contextProvider).value?.email;
    return AuthLayout(
      title: l.authOnboardingTitle,
      lead: l.authOnboardingLead,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (email != null) ...[
            Text(l.authSignedInAs(email), style: context.t.small.copyWith(color: c.ink3)),
            const SizedBox(height: 12),
          ],
          Text(l.authAccountType, style: context.t.label.copyWith(color: c.ink2)),
          const SizedBox(height: 6),
          TSegmented<AccountRole>(
            value: role,
            items: const [AccountRole.buyer, AccountRole.supplier],
            labelOf: (r) => r == AccountRole.buyer ? l.authBuyerOption : l.authSupplierOption,
            onChanged: (r) => setState(() {
              ref.read(pendingRoleProvider.notifier).set(r);
              _region = null;
            }),
            expand: true,
          ),
          const SizedBox(height: 14),
          TField(label: l.authFullName, controller: _name, autofillHints: const [AutofillHints.name]),
          const SizedBox(height: 12),
          TField(label: l.authCompanyName, controller: _company, autofillHints: const [AutofillHints.organizationName]),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TSelect<String?>(
                  label: supplier ? l.authProvince : l.authState,
                  value: _region,
                  items: [null, ...regions],
                  labelOf: (r) => r ?? '—',
                  onChanged: (r) => setState(() => _region = r),
                  expand: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TField(label: l.authCity, controller: _city),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TField(
            label: l.authPhone,
            controller: _phone,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            hint: supplier ? '+90 …' : '+58 …',
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: context.t.data.copyWith(color: c.signal)),
          ],
          const SizedBox(height: 16),
          TButton(label: l.authFinish, expand: true, loading: _busy, onPressed: () => _submit(role)),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: TLink(label: l.signOut, trailing: false, onTap: () => ref.read(authRepositoryProvider).signOut()),
          ),
        ],
      ),
    );
  }
}

/// Geniş ekranda giriş formunun yanında pazarın o anki somut durumu:
/// ürün sayısı, BCV kuru, en yeni alım talepleri.
class _MarketNow extends ConsumerWidget {
  const _MarketNow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final ref0 = ref.watch(referenceProvider).value?.value;
    final now = ref.watch(clockProvider)();
    final rfqs = ref.watch(rfqsProvider).value ?? const <RfqItem>[];
    final products = ref0?.categories.fold<int>(0, (s, x) => s + (x.productCount ?? 0)) ?? 0;
    return Padding(
      padding: const EdgeInsets.only(top: 50),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.authMarketToday, style: t.label.copyWith(color: c.ink3)),
          const SizedBox(height: 8),
          if (products > 0) Text(l.productsCount(products), style: t.heading.copyWith(color: c.ink)),
          if (ref0?.fx != null)
            Text(l.fxLine(f.number(ref0!.fx!.rate, decimals: 2)), style: t.data.copyWith(color: c.ink2)),
          const SizedBox(height: 16),
          if (rfqs.isNotEmpty) ...[
            Text(l.recentRfqsTitle, style: t.subheading.copyWith(color: c.ink)),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: c.paper,
                borderRadius: Shape.r4,
                border: Border.all(color: c.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final r in rfqs.take(4))
                    RfqRow(rfq: r, now: now, dense: true, onTap: () => GoRouter.of(context).go('/solicitudes/${r.id}')),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
