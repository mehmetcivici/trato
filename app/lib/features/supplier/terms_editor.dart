import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories.dart';
import '../../domain/catalog_admin.dart';
import '../../l10n/errors.dart';
import '../../l10n/l10n.dart';
import '../../state/providers.dart';
import '../../theme/theme.dart';
import '../../ui/button.dart';
import '../../ui/field.dart';
import '../../ui/icons.dart';
import 'product_rules.dart';

/// Kayıtlı ürünün ticari koşulları: MOQ, termin, fiyat kademeleri (FOB, USD).
/// Kaydedilmemiş değişiklik [onDirtyChanged] ile üst bileşene bildirilir.
class TermsEditor extends ConsumerStatefulWidget {
  const TermsEditor({super.key, required this.product, this.onSaved, this.onDirtyChanged});
  final MyProduct product;
  final VoidCallback? onSaved;
  final ValueChanged<bool>? onDirtyChanged;

  @override
  ConsumerState<TermsEditor> createState() => _TermsEditorState();
}

class _Row {
  _Row(String q, String p) : qty = TextEditingController(text: q), price = TextEditingController(text: p);
  final TextEditingController qty;
  final TextEditingController price;
  TierRow get value => TierRow(qty.text, price.text);
  void dispose() {
    qty.dispose();
    price.dispose();
  }
}

class _TermsEditorState extends ConsumerState<TermsEditor> {
  late TextEditingController _moq;
  late TextEditingController _lead;
  late List<_Row> _rows;
  String _initial = '';
  bool _dirty = false;
  bool _showErrors = false;
  bool _saving = false;
  Object? _error;
  bool _saved = false;

  String get _lang => Localizations.localeOf(context).languageCode;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initial.isEmpty) _load();
  }

  @override
  void didUpdateWidget(TermsEditor old) {
    super.didUpdateWidget(old);
    // Başka ürün seçildi ya da kayıt sonrası canlı liste yeni değeri getirdi (değişiklik yoksa).
    if (old.product.id != widget.product.id || (!_dirty && _fingerprint(old.product) != _fingerprint(widget.product))) {
      // Eski denetleyiciler TextField'lar onları bıraktıktan sonra (kare sonunda) atılır.
      final stale = [
        _moq,
        _lead,
        for (final r in _rows) ...[r.qty, r.price],
      ];
      _load();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final c in stale) {
          c.dispose();
        }
      });
    }
  }

  static String _fingerprint(MyProduct p) =>
      '${p.id}|${p.moq}|${p.leadTimeDays}|${[for (final t in p.tiers) '${t.minQty}:${t.unitPriceUsd}'].join(',')}';

  void _load() {
    final p = widget.product;
    final lang = _lang;
    _moq = TextEditingController(text: formatInput(p.moq, lang))..addListener(_changed);
    _lead = TextEditingController(text: '${p.leadTimeDays}')..addListener(_changed);
    _rows = [
      for (final t in p.tiers) _Row(formatInput(t.minQty, lang), formatInput(t.unitPriceUsd, lang)),
      if (p.tiers.isEmpty) _Row(formatInput(p.moq, lang), ''),
    ];
    for (final r in _rows) {
      r.qty.addListener(_changed);
      r.price.addListener(_changed);
    }
    _initial = _snapshot();
    _dirty = false;
    _showErrors = false;
    _error = null;
  }

  String _snapshot() => [_moq.text, _lead.text, for (final r in _rows) '${r.qty.text}|${r.price.text}'].join(';');

  void _changed() {
    final d = _snapshot() != _initial;
    if (d != _dirty) {
      setState(() => _dirty = d);
      widget.onDirtyChanged?.call(d);
    } else {
      setState(() {});
    }
    if (_saved) setState(() => _saved = false);
  }

  void _disposeAll() {
    _moq.dispose();
    _lead.dispose();
    for (final r in _rows) {
      r.dispose();
    }
  }

  @override
  void dispose() {
    _disposeAll();
    super.dispose();
  }

  void _addRow() {
    final r = _Row('', '');
    r.qty.addListener(_changed);
    r.price.addListener(_changed);
    setState(() => _rows.add(r));
    _changed();
  }

  void _removeRow(int i) {
    final r = _rows.removeAt(i);
    r.dispose();
    _changed();
  }

  Future<void> _save() async {
    final lang = _lang;
    final tiers = [for (final r in _rows) r.value];
    final v = validateTerms(moq: _moq.text, leadTime: _lead.text, tiers: tiers, lang: lang);
    setState(() {
      _showErrors = true;
      _error = null;
    });
    if (!v.ok) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(catalogAdminRepositoryProvider)
          .updateProductTerms(
            widget.product.id,
            termsFrom(moq: _moq.text, leadTime: _lead.text, tiers: tiers, lang: lang),
          );
      if (!mounted) return;
      setState(() {
        _initial = _snapshot();
        _dirty = false;
        _saved = true;
        _showErrors = false;
      });
      widget.onDirtyChanged?.call(false);
      widget.onSaved?.call();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _tierMessage(L10n l, TierIssue i) => switch (i) {
    TierIssue.qty => l.supplierTierQtyInvalid,
    TierIssue.price => l.supplierTierPriceInvalid,
    TierIssue.orderQty => l.supplierTierOrderQty,
    TierIssue.orderPrice => l.supplierTierOrderPrice,
    TierIssue.firstMoq => l.supplierTierFirstMoq,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final lang = _lang;
    final tiers = [for (final r in _rows) r.value];
    final v = validateTerms(moq: _moq.text, leadTime: _lead.text, tiers: tiers, lang: lang);
    final firstPrice = tiers
        .map((r) => parseDecimal(r.price, lang))
        .firstWhere((p) => p != null && p.isFinite && p > 0, orElse: () => null);
    final unit = l.unitOne(widget.product.unit);
    final numFmt = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];
    const kb = TextInputType.numberWithOptions(decimal: true);

    Widget rowFor(int i) {
      final r = _rows[i];
      final issues = _showErrors ? (v.tiers[i] ?? const <TierIssue>[]) : const <TierIssue>[];
      final price = parseDecimal(r.price.text, lang);
      final disc = firstPrice == null || price == null || !price.isFinite ? null : tierDiscountPct(firstPrice, price);
      return Padding(
        key: ObjectKey(r),
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TField(
                    controller: r.qty,
                    hint: l.supplierTierQtyHint(unit),
                    keyboardType: kb,
                    inputFormatters: numFmt,
                    textAlign: TextAlign.right,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TField(
                    controller: r.price,
                    hint: l.supplierTierPriceHint,
                    keyboardType: kb,
                    inputFormatters: numFmt,
                    textAlign: TextAlign.right,
                  ),
                ),
                SizedBox(
                  width: 52,
                  child: Text(
                    disc == null ? '' : '−${f.pct(disc.roundToDouble())}',
                    textAlign: TextAlign.right,
                    style: t.data.copyWith(color: c.ok),
                  ),
                ),
                TIconButton(
                  icon: AppIcons.close,
                  tooltip: l.supplierTierRemove,
                  onPressed: _rows.length > 1 ? () => _removeRow(i) : null,
                ),
              ],
            ),
            for (final is_ in issues)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(_tierMessage(l, is_), style: t.small.copyWith(color: c.signal, fontSize: 12)),
              ),
          ],
        ),
      );
    }

    String? fieldError(TermsIssue i, String msg) => _showErrors && v.fields.contains(i) ? msg : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TField(
                label: l.supplierMoqLabel(unit),
                controller: _moq,
                keyboardType: kb,
                inputFormatters: numFmt,
                errorText: fieldError(TermsIssue.moq, l.supplierMoqInvalid),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TField(
                label: l.supplierLeadTimeLabel,
                controller: _lead,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                errorText: fieldError(TermsIssue.leadTime, l.supplierLeadTimeInvalid),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(l.supplierTiersTitle, style: t.subheading.copyWith(color: c.ink)),
        const SizedBox(height: 2),
        Text(l.supplierTiersHint, style: t.data.copyWith(color: c.ink2)),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(l.supplierTierQtyCol, style: t.label.copyWith(color: c.ink3)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(l.supplierTierPriceCol, style: t.label.copyWith(color: c.ink3)),
            ),
            SizedBox(width: 52 + context.controlHeight),
          ],
        ),
        const SizedBox(height: 6),
        for (var i = 0; i < _rows.length; i++) rowFor(i),
        if (_showErrors && v.fields.contains(TermsIssue.needTier))
          Text(l.supplierTierNeedOne, style: t.small.copyWith(color: c.signal, fontSize: 12)),
        if (_showErrors && v.fields.contains(TermsIssue.tooMany))
          Text(l.supplierTierTooMany(maxTiers), style: t.small.copyWith(color: c.signal, fontSize: 12)),
        Align(
          alignment: Alignment.centerLeft,
          child: TButton(
            label: l.supplierTierAdd,
            icon: AppIcons.add,
            kind: TButtonKind.ghost,
            onPressed: _rows.length >= maxTiers ? null : _addRow,
          ),
        ),
        const SizedBox(height: 12),
        if (_error != null)
          Container(
            key: const ValueKey('terms-error'),
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: c.signalWash, borderRadius: Shape.r4),
            child: Row(
              children: [
                Icon(
                  _error is RepoException && (_error! as RepoException).code == 'offline'
                      ? AppIcons.offline
                      : AppIcons.error,
                  size: 16,
                  color: c.signal,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${describeError(l, _error!)} ${l.supplierNotSavedKept}',
                    style: t.data.copyWith(color: c.ink),
                  ),
                ),
                TButton(label: l.retry, small: true, kind: TButtonKind.secondary, onPressed: _saving ? null : _save),
              ],
            ),
          ),
        Row(
          children: [
            Expanded(
              child: Text(
                _saved ? l.supplierSaved : (_dirty ? l.supplierUnsaved : ''),
                style: t.data.copyWith(color: _saved ? c.ok : c.tagDeep),
              ),
            ),
            TButton(label: l.supplierSaveTerms, loading: _saving, onPressed: _dirty && !_saving ? _save : null),
          ],
        ),
      ],
    );
  }
}
