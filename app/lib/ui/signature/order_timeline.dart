import 'package:flutter/material.dart';

import '../../domain/models.dart';
import '../../l10n/l10n.dart';
import '../../theme/theme.dart';

enum TimelineLayout { auto, horizontal, vertical }

enum _Stop { done, current, todo }

/// İmza öge 5 — Sipariş çizelgesi. Geniş alanda yatay, darda dikey durak
/// çizgisi; tamamlanan duraklar dolu, şimdiki durak `tag` halkalı.
class OrderTimeline extends StatelessWidget {
  const OrderTimeline({super.key, required this.order, this.layout = TimelineLayout.auto, this.compact = false});

  final Order order;
  final TimelineLayout layout;

  /// Dikey düzende yalnız tamamlanan + şimdiki + sıradaki durak.
  final bool compact;

  int get _lastDone {
    if (order.status != OrderStatus.cancelled) return order.status.step;
    var best = -1;
    for (final e in order.events) {
      if (e.status != OrderStatus.cancelled && e.status.step > best) best = e.status.step;
    }
    return best;
  }

  _Stop _state(int i) {
    final last = _lastDone;
    if (i < last) return _Stop.done;
    if (i == last) return order.status == OrderStatus.cancelled ? _Stop.done : _Stop.current;
    return _Stop.todo;
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${order.number}: ${context.l.orderStatus(order.status.wire)}',
      child: LayoutBuilder(
        builder: (context, box) {
          final horizontal = switch (layout) {
            TimelineLayout.horizontal => true,
            TimelineLayout.vertical => false,
            TimelineLayout.auto => box.maxWidth >= 600,
          };
          return horizontal ? _horizontal(context) : _vertical(context);
        },
      ),
    );
  }

  Widget _dot(BuildContext context, _Stop s, {bool cancelled = false}) {
    final c = context.c;
    final size = 12.0;
    final fill = cancelled ? c.signal : (s == _Stop.todo ? c.paper : c.sea);
    final border = cancelled ? c.signal : (s == _Stop.todo ? c.lineStrong : c.sea);
    return Container(
      width: size + 6,
      height: size + 6,
      alignment: Alignment.center,
      decoration: s == _Stop.current
          ? BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: c.tag, width: 3),
            )
          : null,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: fill,
          border: Border.all(color: border, width: 2),
        ),
      ),
    );
  }

  Widget _horizontal(BuildContext context) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    final stops = OrderStatus.timeline;
    return ExcludeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < stops.length; i++)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Tam hücre genişliği: bağlantı çizgisi bir sonraki durağa kadar uzansın
                  // (genişlik verilmezse Stack nokta kadar kalır, çizgi 9 dp'lik kırıntı olur).
                  SizedBox(
                    height: 18,
                    width: double.infinity,
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        if (i < stops.length - 1)
                          Positioned(
                            left: 9,
                            right: 0,
                            child: Container(height: 2, color: _state(i + 1) == _Stop.todo ? c.line : c.sea),
                          ),
                        _dot(context, _state(i)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Text(
                      l.orderStatusShort(stops[i].wire),
                      maxLines: 2,
                      style: t.small.copyWith(
                        fontSize: 11.5,
                        color: _state(i) == _Stop.todo ? c.ink3 : c.ink,
                        fontVariations: _state(i) == _Stop.current
                            ? const [FontVariation('wght', 650), FontVariation('wdth', 84)]
                            : null,
                      ),
                    ),
                  ),
                  if (order.reachedAt(stops[i]) case final d?)
                    Text(f.dateShort(d), style: t.small.copyWith(color: c.ink3)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _vertical(BuildContext context) {
    final c = context.c;
    final t = context.t;
    final l = context.l;
    final f = context.fmt;
    var indices = List<int>.generate(OrderStatus.timeline.length, (i) => i);
    if (compact) {
      final last = _lastDone;
      indices = indices.where((i) => i <= last + 1).toList();
    }
    final notes = {for (final e in order.events) e.status: e.note};
    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var n = 0; n < indices.length; n++)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 18,
                    child: Column(
                      children: [
                        _dot(context, _state(indices[n])),
                        if (n < indices.length - 1)
                          Expanded(
                            child: Container(width: 2, color: _state(indices[n] + 1) == _Stop.todo ? c.line : c.sea),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: n < indices.length - 1 ? 14 : 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Expanded(
                                child: Text(
                                  l.orderStatus(OrderStatus.timeline[indices[n]].wire),
                                  style: (_state(indices[n]) == _Stop.current ? t.dataStrong : t.data).copyWith(
                                    color: _state(indices[n]) == _Stop.todo ? c.ink3 : c.ink,
                                  ),
                                ),
                              ),
                              if (order.reachedAt(OrderStatus.timeline[indices[n]]) case final d?)
                                Text(f.dateTime(d), style: t.small.copyWith(color: c.ink3)),
                            ],
                          ),
                          if ((notes[OrderStatus.timeline[indices[n]]] ?? '').isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                notes[OrderStatus.timeline[indices[n]]]!,
                                style: t.small.copyWith(color: c.ink2, fontSize: 12),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (order.status == OrderStatus.cancelled)
            Row(
              children: [
                _dot(context, _Stop.done, cancelled: true),
                const SizedBox(width: 10),
                Text(l.orderStatus('cancelled'), style: t.dataStrong.copyWith(color: c.signal)),
              ],
            ),
        ],
      ),
    );
  }
}
