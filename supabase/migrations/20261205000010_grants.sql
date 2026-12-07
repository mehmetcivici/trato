-- Trato · işlev yetkileri. Önce herkesten alınır, sonra hedefli verilir.

revoke execute on all functions in schema public  from public, anon, authenticated;
revoke execute on all functions in schema private from public, anon, authenticated;
grant  execute on all functions in schema public  to service_role;
grant  execute on all functions in schema private to service_role;

-- RLS politikalarında ve görünümlerde çağrılan yardımcılar (sorgulayan rolün yetkisiyle çalışır).
grant execute on function
  public.l10n(jsonb, text),
  public.current_company_id(),
  public.current_company_kind(),
  public.current_account_role(),
  public.is_admin(),
  private.is_counterpart_of(uuid),
  private.is_counterpart_profile(uuid),
  private.is_conversation_participant(uuid)
to anon, authenticated;

grant execute on function
  private.is_conversation_participant_text(text),
  private.is_order_participant_text(text)
to authenticated;

-- Herkese açık okuma RPC'leri (security invoker) ve kullandıkları iç hesap.
grant execute on function
  public.list_products(text, text, text, text, text, int, int),
  public.estimate_landed_cost(uuid, numeric, text),
  private.landed_calc(numeric, numeric, numeric, numeric, numeric, numeric, numeric, numeric, numeric),
  private.fold(text)
to anon, authenticated;

-- Oturum açmış kullanıcı RPC'leri (rol/taraf denetimi işlevlerin içinde).
grant execute on function
  public.complete_onboarding(text, text, text, text, text, text, text),
  public.start_conversation(uuid),
  public.start_conversation_from_rfq(uuid),
  public.send_message(uuid, text, text, uuid, public.message_kind, uuid, uuid, text, jsonb),
  public.mark_conversation_read(uuid),
  public.send_quote(uuid, jsonb, jsonb),
  public.respond_quote(uuid, boolean),
  public.withdraw_quote(uuid),
  public.advance_order(uuid, public.order_status, text, text, text, text),
  public.report_payment(uuid, public.payment_method, numeric, text, text),
  public.confirm_payment(uuid),
  public.reserve_container_slot(uuid, numeric, uuid),
  public.cancel_container_slot(uuid),
  public.submit_review(uuid, int, text),
  public.admin_set_verification(uuid, public.verification_status, text)
to authenticated;

-- run_maintenance yalnız service_role (zamanlayıcı / sunucu).
