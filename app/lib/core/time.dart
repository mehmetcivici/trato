/// Sunucu zaman damgaları (`timestamptz`, UTC: `…+00:00`) ayrıştırılırken
/// cihazın yerel saatine çevrilir. Anlık değer aynı kalır (sıralama ve
/// karşılaştırma etkilenmez); yalnız takvim alanları (gün, saat) yerel olur —
/// böylece Caracas'ta (UTC−4) 02:30Z mesajı önceki günün 22:30'u görünür.
/// Saat dilimsiz tarih (`2026-12-20`) zaten yerel gece yarısıdır; değişmez.
library;

DateTime parseTimestamp(String raw) => DateTime.parse(raw).toLocal();

DateTime? parseTimestampOrNull(Object? raw) => raw == null ? null : parseTimestamp(raw as String);
