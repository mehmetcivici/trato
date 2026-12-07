import 'package:flutter/material.dart';

/// Tek yerden ikon seçimi. Köşeli ("sharp") çizgi ikonlar: 4 px köşe ve
/// dikdörtgen düğme diliyle uyumlu. İkon seti değişirse yalnız burası değişir.
abstract final class AppIcons {
  static const market = Icons.storefront_sharp;
  static const rfqs = Icons.request_quote_outlined;
  static const messages = Icons.chat_bubble_outline_sharp;
  static const orders = Icons.receipt_long_sharp;
  static const account = Icons.person_outline_sharp;
  static const myProducts = Icons.inventory_2_outlined;

  static const search = Icons.search_sharp;
  static const back = Icons.arrow_back_sharp;
  static const close = Icons.close_sharp;
  static const send = Icons.send_sharp;
  static const attach = Icons.attach_file_sharp;
  static const share = Icons.ios_share_sharp;
  static const check = Icons.check_sharp;
  static const verified = Icons.verified_outlined;
  static const add = Icons.add_sharp;
  static const remove = Icons.remove_sharp;
  static const expand = Icons.expand_more_sharp;
  static const chevron = Icons.chevron_right_sharp;
  static const translate = Icons.translate_sharp;
  static const offline = Icons.cloud_off_sharp;
  static const copy = Icons.content_copy_sharp;
  static const clock = Icons.schedule_sharp;
  static const info = Icons.info_outline_sharp;
  static const refresh = Icons.refresh_sharp;
  static const panel = Icons.view_sidebar_outlined;
  static const port = Icons.anchor_sharp;
  static const error = Icons.error_outline_sharp;
  static const empty = Icons.inbox_outlined;
  static const queued = Icons.schedule_send_outlined;
  static const payment = Icons.payments_outlined;
  static const document = Icons.description_outlined;
  static const star = Icons.star_sharp;
  static const sort = Icons.swap_vert_sharp;
  static const bell = Icons.notifications_none_sharp;
  static const bookmark = Icons.bookmark_border_sharp;
  static const bookmarkOn = Icons.bookmark_sharp;
  static const lock = Icons.lock_outline_sharp;
  static const edit = Icons.edit_outlined;
  static const sample = Icons.inventory_2_outlined;

  /// Bilgi notu. [info] (`info_outline_sharp`) paketteki MaterialIcons
  /// glifinde "i" çizilmiyor, düz daire görünüyor; bu glif sağlam.
  static const note = Icons.info_outlined;
}
