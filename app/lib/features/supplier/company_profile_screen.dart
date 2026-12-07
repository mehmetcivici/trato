import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/breakpoints.dart';
import '../../domain/catalog_admin.dart';
import '../../domain/models.dart';
import '../../l10n/errors.dart';
import '../../l10n/l10n.dart';
import '../../state/providers.dart';
import '../../theme/theme.dart';
import '../../ui/basics.dart';
import '../../ui/button.dart';
import '../../ui/field.dart';
import '../../ui/pane.dart';
import '../../ui/signature/supplier_badge.dart';
import '../../ui/states.dart';
import 'catalog_providers.dart';

/// Etiket solda, değer sağda; uzun değer (adres) satıra sığmazsa kırılır.
class _Kv extends StatelessWidget {
  const _Kv(this.label, this.value, {this.divider = true});
  final String label;
  final String value;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: divider
          ? BoxDecoration(
              border: Border(bottom: BorderSide(color: c.line)),
            )
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(label, style: context.t.data.copyWith(color: c.ink2)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: context.t.data.copyWith(color: c.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// Şirket profili (`/cuenta/empresa`), tedarikçi ve alıcı için aynı ekran:
/// salt okunur vitrin alanları + özel alanlar ("herkese açık değildir") +
/// doğrulama durumu ve `request_verification`. Düzenleme web panelinde.
class CompanyProfileScreen extends ConsumerWidget {
  const CompanyProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final l = context.l;
    final value = ref.watch(myCompanyProvider);
    return ColoredBox(
      color: c.ground,
      child: Column(
        children: [
          PaneHeader(
            title: l.supplierCompanyProfile,
            subtitle: value.value?.name,
            onBack: () => context.canPop() ? context.pop() : context.go('/cuenta'),
          ),
          Expanded(
            child: AsyncView(
              value: value,
              onRetry: () => ref.invalidate(myCompanyProvider),
              data: (co) => _Profile(company: co),
            ),
          ),
        ],
      ),
    );
  }
}

class _Profile extends ConsumerWidget {
  const _Profile({required this.company});
  final CompanyProfile company;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final size = LayoutSize.of(context);
    final co = company;
    final ports = ref.watch(portNamesProvider);
    String dash(String? v) => (v == null || v.trim().isEmpty) ? '—' : v;

    final public = TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: l.supplierPublicSection, subtitle: l.supplierPublicHint),
          _Kv(l.supplierFieldName, co.name),
          _Kv(l.supplierFieldPlace, dash([co.city, co.region].whereType<String>().join(', '))),
          _Kv(l.supplierFactPort, co.mainPort == null ? '—' : (ports[co.mainPort] ?? co.mainPort!)),
          if (co.isSupplier) ...[
            _Kv(l.supplierFactFounded, dash(co.foundedYear?.toString())),
            _Kv(l.supplierFactEmployees, dash(co.employeesRange)),
            _Kv(l.supplierFactExportSince, dash(co.exportSince?.toString())),
            _Kv(l.supplierFieldCerts, co.certifications.isEmpty ? '—' : co.certifications.join(', ')),
            _Kv(l.supplierFieldWebsite, dash(co.website)),
            const SizedBox(height: 10),
            Text(l.supplierFieldAbout, style: t.data.copyWith(color: c.ink2)),
            const SizedBox(height: 4),
            Text(dash(co.about.resolve(context.lang)), style: t.body.copyWith(color: c.ink)),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TLink(label: l.supplierSeeStorefront, onTap: () => context.go('/proveedores/${co.slug}')),
            ),
          ],
        ],
      ),
    );

    final private = TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: l.supplierPrivateSection, subtitle: l.supplierPrivateHint),
          _Kv(l.supplierFieldLegalName, dash(co.legalName)),
          _Kv(co.isSupplier ? l.supplierFieldTaxIdTr : l.supplierFieldTaxIdVe, dash(co.taxId)),
          _Kv(l.supplierFieldAddress, dash(co.address), divider: false),
        ],
      ),
    );

    final children = [
      _Verification(company: co),
      const SizedBox(height: 16),
      public,
      const SizedBox(height: 16),
      private,
      const SizedBox(height: 16),
      WebPanelNote(text: l.supplierWebPanelCompany, path: '/proveedor/empresa'),
    ];
    return ListView(
      padding: EdgeInsets.all(size.isCompact ? 16 : 24),
      children: [
        ContentWidth(
          maxWidth: 720,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ],
    );
  }
}

class _Verification extends ConsumerStatefulWidget {
  const _Verification({required this.company});
  final CompanyProfile company;

  @override
  ConsumerState<_Verification> createState() => _VerificationState();
}

class _VerificationState extends ConsumerState<_Verification> {
  final _note = TextEditingController();
  bool _busy = false;
  Object? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _request() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(catalogAdminRepositoryProvider).requestVerification(note: _note.text);
      ref.invalidate(myCompanyProvider);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final co = widget.company;
    final canRequest = co.verification == Verification.none || co.verification == Verification.rejected;
    final status = switch (co.verification) {
      Verification.verified => l.supplierVerifVerified,
      Verification.pending => l.supplierVerifPending(
        co.verificationRequestedAt == null ? '—' : f.date(co.verificationRequestedAt!.toLocal()),
      ),
      Verification.rejected => l.supplierVerifRejected,
      Verification.none => l.supplierVerifNone,
    };
    return TCard(
      key: const ValueKey('verification-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(l.supplierVerifTitle, style: t.heading.copyWith(color: c.ink)),
              ),
              VerificationMark(co.verification),
            ],
          ),
          const SizedBox(height: 6),
          Text(status, style: t.body.copyWith(color: c.ink2)),
          if (co.verification == Verification.rejected && (co.adminNote ?? '').isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(l.supplierVerifAdminNote(co.adminNote!), style: t.data.copyWith(color: c.signal)),
          ],
          if (canRequest) ...[
            const SizedBox(height: 12),
            TField(controller: _note, label: l.supplierVerifNoteLabel, hint: l.supplierVerifNoteHint, maxLines: 2),
            const SizedBox(height: 10),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(describeError(l, _error!), style: t.data.copyWith(color: c.signal)),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TButton(label: l.supplierVerifRequest, loading: _busy, onPressed: _busy ? null : _request),
            ),
          ],
        ],
      ),
    );
  }
}
