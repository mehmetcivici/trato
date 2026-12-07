
export type Json = string | number | boolean | null | { [key: string]: Json | undefined } | Json[]

export type Database = {
  
  "graphql_public": {
          Tables: {
            [_ in never]: never
          }
          Views: {
            [_ in never]: never
          }
          Functions: {
            "graphql":
{ Args: { "extensions"?: Json,"operationName"?: string,"query"?: string,"variables"?: Json }; Returns: Json
                           }
          }
          Enums: {
            [_ in never]: never
          }
          CompositeTypes: {
            [_ in never]: never
          }
        },"public": {
          Tables: {
            "categories": {
                  Row: {
                    "hs_chapter": string | null,"id": string,"image_credit": Json | null,"image_path": string | null,"name": NonNullable<Json>,"parent_id": string | null,"slug": string,"sort": number
                  }
                  Insert: {
                    "hs_chapter"?: string | null,"id"?: string,"image_credit"?: Json | null,"image_path"?: string | null,"name": NonNullable<Json>,"parent_id"?: string | null,"slug": string,"sort"?: number
                  }
                  Update: {
                    "hs_chapter"?: string | null,"id"?: string,"image_credit"?: Json | null,"image_path"?: string | null,"name"?: NonNullable<Json>,"parent_id"?: string | null,"slug"?: string,"sort"?: number
                  }
                  Relationships: [
                    {
      foreignKeyName: "categories_parent_id_fkey"
      columns: ["parent_id"]
isOneToOne: false
      referencedRelation: "categories"
      referencedColumns: ["id"]
    }
                  ]
                },"companies": {
                  Row: {
                    "about": NonNullable<Json>,"avg_response_minutes": number | null,"certifications": (string)[],"city": string | null,"country": string,"cover_path": string | null,"created_at": string,"employees_range": string | null,"export_since": number | null,"founded_year": number | null,"id": string,"kind": Database["public"]['Enums']["company_kind"],"logo_path": string | null,"main_port": string | null,"name": string,"owner_id": string,"rating_avg": number | null,"rating_count": number,"region": string | null,"slug": string,"verification": Database["public"]['Enums']["verification_status"],"verification_requested_at": string | null,"verified_at": string | null,"website": string | null
                  }
                  Insert: {
                    "about"?: NonNullable<Json>,"avg_response_minutes"?: number | null,"certifications"?: (string)[],"city"?: string | null,"country": string,"cover_path"?: string | null,"created_at"?: string,"employees_range"?: string | null,"export_since"?: number | null,"founded_year"?: number | null,"id"?: string,"kind": Database["public"]['Enums']["company_kind"],"logo_path"?: string | null,"main_port"?: string | null,"name": string,"owner_id": string,"rating_avg"?: number | null,"rating_count"?: number,"region"?: string | null,"slug": string,"verification"?: Database["public"]['Enums']["verification_status"],"verification_requested_at"?: string | null,"verified_at"?: string | null,"website"?: string | null
                  }
                  Update: {
                    "about"?: NonNullable<Json>,"avg_response_minutes"?: number | null,"certifications"?: (string)[],"city"?: string | null,"country"?: string,"cover_path"?: string | null,"created_at"?: string,"employees_range"?: string | null,"export_since"?: number | null,"founded_year"?: number | null,"id"?: string,"kind"?: Database["public"]['Enums']["company_kind"],"logo_path"?: string | null,"main_port"?: string | null,"name"?: string,"owner_id"?: string,"rating_avg"?: number | null,"rating_count"?: number,"region"?: string | null,"slug"?: string,"verification"?: Database["public"]['Enums']["verification_status"],"verification_requested_at"?: string | null,"verified_at"?: string | null,"website"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "companies_main_port_fkey"
      columns: ["main_port"]
isOneToOne: false
      referencedRelation: "ports"
      referencedColumns: ["code"]
    },{
      foreignKeyName: "companies_owner_id_fkey"
      columns: ["owner_id"]
isOneToOne: true
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    }
                  ]
                },"company_private": {
                  Row: {
                    "address": string | null,"company_id": string,"legal_name": string | null,"tax_id": string | null,"verification_note": string | null,"verification_request_note": string | null
                  }
                  Insert: {
                    "address"?: string | null,"company_id": string,"legal_name"?: string | null,"tax_id"?: string | null,"verification_note"?: string | null,"verification_request_note"?: string | null
                  }
                  Update: {
                    "address"?: string | null,"company_id"?: string,"legal_name"?: string | null,"tax_id"?: string | null,"verification_note"?: string | null,"verification_request_note"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "company_private_company_id_fkey"
      columns: ["company_id"]
isOneToOne: true
      referencedRelation: "admin_verification_queue"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "company_private_company_id_fkey"
      columns: ["company_id"]
isOneToOne: true
      referencedRelation: "companies"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "company_private_company_id_fkey"
      columns: ["company_id"]
isOneToOne: true
      referencedRelation: "supplier_directory"
      referencedColumns: ["id"]
    }
                  ]
                },"conversations": {
                  Row: {
                    "buyer_company_id": string,"buyer_last_read_at": string | null,"buyer_unread": number,"created_at": string,"id": string,"last_message_at": string | null,"last_message_kind": Database["public"]['Enums']["message_kind"] | null,"last_message_preview": string | null,"last_message_translations": NonNullable<Json>,"supplier_company_id": string,"supplier_last_read_at": string | null,"supplier_unread": number
                  }
                  Insert: {
                    "buyer_company_id": string,"buyer_last_read_at"?: string | null,"buyer_unread"?: number,"created_at"?: string,"id"?: string,"last_message_at"?: string | null,"last_message_kind"?: Database["public"]['Enums']["message_kind"] | null,"last_message_preview"?: string | null,"last_message_translations"?: NonNullable<Json>,"supplier_company_id": string,"supplier_last_read_at"?: string | null,"supplier_unread"?: number
                  }
                  Update: {
                    "buyer_company_id"?: string,"buyer_last_read_at"?: string | null,"buyer_unread"?: number,"created_at"?: string,"id"?: string,"last_message_at"?: string | null,"last_message_kind"?: Database["public"]['Enums']["message_kind"] | null,"last_message_preview"?: string | null,"last_message_translations"?: NonNullable<Json>,"supplier_company_id"?: string,"supplier_last_read_at"?: string | null,"supplier_unread"?: number
                  }
                  Relationships: [
                    {
      foreignKeyName: "conversations_buyer_company_id_fkey"
      columns: ["buyer_company_id"]
isOneToOne: false
      referencedRelation: "admin_verification_queue"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "conversations_buyer_company_id_fkey"
      columns: ["buyer_company_id"]
isOneToOne: false
      referencedRelation: "companies"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "conversations_buyer_company_id_fkey"
      columns: ["buyer_company_id"]
isOneToOne: false
      referencedRelation: "supplier_directory"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "conversations_supplier_company_id_fkey"
      columns: ["supplier_company_id"]
isOneToOne: false
      referencedRelation: "admin_verification_queue"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "conversations_supplier_company_id_fkey"
      columns: ["supplier_company_id"]
isOneToOne: false
      referencedRelation: "companies"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "conversations_supplier_company_id_fkey"
      columns: ["supplier_company_id"]
isOneToOne: false
      referencedRelation: "supplier_directory"
      referencedColumns: ["id"]
    }
                  ]
                },"duty_rates": {
                  Row: {
                    "ad_valorem_pct": number,"confidence": string | null,"customs_fee_pct": number,"hs_chapter": string,"iva_pct": number,"note": NonNullable<Json>,"range_high": number | null,"range_low": number | null,"source": string | null,"updated_at": string
                  }
                  Insert: {
                    "ad_valorem_pct": number,"confidence"?: string | null,"customs_fee_pct"?: number,"hs_chapter": string,"iva_pct"?: number,"note"?: NonNullable<Json>,"range_high"?: number | null,"range_low"?: number | null,"source"?: string | null,"updated_at"?: string
                  }
                  Update: {
                    "ad_valorem_pct"?: number,"confidence"?: string | null,"customs_fee_pct"?: number,"hs_chapter"?: string,"iva_pct"?: number,"note"?: NonNullable<Json>,"range_high"?: number | null,"range_low"?: number | null,"source"?: string | null,"updated_at"?: string
                  }
                  Relationships: [
                    
                  ]
                },"duty_rates_hs": {
                  Row: {
                    "ad_valorem_pct": number,"confidence": string | null,"hs_prefix": string,"note": NonNullable<Json>,"range_high": number | null,"range_low": number | null,"source": string | null,"updated_at": string
                  }
                  Insert: {
                    "ad_valorem_pct": number,"confidence"?: string | null,"hs_prefix": string,"note"?: NonNullable<Json>,"range_high"?: number | null,"range_low"?: number | null,"source"?: string | null,"updated_at"?: string
                  }
                  Update: {
                    "ad_valorem_pct"?: number,"confidence"?: string | null,"hs_prefix"?: string,"note"?: NonNullable<Json>,"range_high"?: number | null,"range_low"?: number | null,"source"?: string | null,"updated_at"?: string
                  }
                  Relationships: [
                    
                  ]
                },"favorites": {
                  Row: {
                    "created_at": string,"product_id": string,"profile_id": string
                  }
                  Insert: {
                    "created_at"?: string,"product_id": string,"profile_id": string
                  }
                  Update: {
                    "created_at"?: string,"product_id"?: string,"profile_id"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "favorites_product_id_fkey"
      columns: ["product_id"]
isOneToOne: false
      referencedRelation: "products"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "favorites_profile_id_fkey"
      columns: ["profile_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    }
                  ]
                },"freight_rates": {
                  Row: {
                    "as_of": string | null,"confidence": string | null,"container_type": string,"dest_port": string,"id": string,"origin_port": string,"source": string | null,"transit_days": number,"usable_cbm": number,"usd": number,"usd_high": number | null,"usd_low": number | null,"valid_from": string
                  }
                  Insert: {
                    "as_of"?: string | null,"confidence"?: string | null,"container_type": string,"dest_port": string,"id"?: string,"origin_port": string,"source"?: string | null,"transit_days": number,"usable_cbm": number,"usd": number,"usd_high"?: number | null,"usd_low"?: number | null,"valid_from"?: string
                  }
                  Update: {
                    "as_of"?: string | null,"confidence"?: string | null,"container_type"?: string,"dest_port"?: string,"id"?: string,"origin_port"?: string,"source"?: string | null,"transit_days"?: number,"usable_cbm"?: number,"usd"?: number,"usd_high"?: number | null,"usd_low"?: number | null,"valid_from"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "freight_rates_dest_port_fkey"
      columns: ["dest_port"]
isOneToOne: false
      referencedRelation: "ports"
      referencedColumns: ["code"]
    },{
      foreignKeyName: "freight_rates_origin_port_fkey"
      columns: ["origin_port"]
isOneToOne: false
      referencedRelation: "ports"
      referencedColumns: ["code"]
    }
                  ]
                },"fx_rates": {
                  Row: {
                    "base": string,"fetched_at": string,"id": number,"quote": string,"rate": number,"source": string
                  }
                  Insert: {
                    "base"?: string,"fetched_at"?: string,"id"?: never,"quote"?: string,"rate": number,"source": string
                  }
                  Update: {
                    "base"?: string,"fetched_at"?: string,"id"?: never,"quote"?: string,"rate"?: number,"source"?: string
                  }
                  Relationships: [
                    
                  ]
                },"messages": {
                  Row: {
                    "attachment_meta": Json | null,"attachment_path": string | null,"body": string,"client_id": string,"conversation_id": string,"created_at": string,"id": string,"kind": Database["public"]['Enums']["message_kind"],"lang": string | null,"product_id": string | null,"quote_id": string | null,"rfq_id": string | null,"sender_id": string | null,"system_event": string | null,"translations": NonNullable<Json>
                  }
                  Insert: {
                    "attachment_meta"?: Json | null,"attachment_path"?: string | null,"body"?: string,"client_id"?: string,"conversation_id": string,"created_at"?: string,"id"?: string,"kind"?: Database["public"]['Enums']["message_kind"],"lang"?: string | null,"product_id"?: string | null,"quote_id"?: string | null,"rfq_id"?: string | null,"sender_id"?: string | null,"system_event"?: string | null,"translations"?: NonNullable<Json>
                  }
                  Update: {
                    "attachment_meta"?: Json | null,"attachment_path"?: string | null,"body"?: string,"client_id"?: string,"conversation_id"?: string,"created_at"?: string,"id"?: string,"kind"?: Database["public"]['Enums']["message_kind"],"lang"?: string | null,"product_id"?: string | null,"quote_id"?: string | null,"rfq_id"?: string | null,"sender_id"?: string | null,"system_event"?: string | null,"translations"?: NonNullable<Json>
                  }
                  Relationships: [
                    {
      foreignKeyName: "messages_conversation_id_fkey"
      columns: ["conversation_id"]
isOneToOne: false
      referencedRelation: "conversations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "messages_product_id_fkey"
      columns: ["product_id"]
isOneToOne: false
      referencedRelation: "products"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "messages_quote_id_fkey"
      columns: ["quote_id"]
isOneToOne: false
      referencedRelation: "quotes"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "messages_rfq_id_fkey"
      columns: ["rfq_id"]
isOneToOne: false
      referencedRelation: "rfq_board"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "messages_rfq_id_fkey"
      columns: ["rfq_id"]
isOneToOne: false
      referencedRelation: "rfqs"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "messages_sender_id_fkey"
      columns: ["sender_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    }
                  ]
                },"notifications": {
                  Row: {
                    "created_at": string,"id": string,"kind": string,"payload": NonNullable<Json>,"read_at": string | null,"user_id": string
                  }
                  Insert: {
                    "created_at"?: string,"id"?: string,"kind": string,"payload"?: NonNullable<Json>,"read_at"?: string | null,"user_id": string
                  }
                  Update: {
                    "created_at"?: string,"id"?: string,"kind"?: string,"payload"?: NonNullable<Json>,"read_at"?: string | null,"user_id"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "notifications_user_id_fkey"
      columns: ["user_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    }
                  ]
                },"order_events": {
                  Row: {
                    "actor_id": string | null,"attachment_path": string | null,"created_at": string,"id": string,"note": string,"order_id": string,"status": Database["public"]['Enums']["order_status"]
                  }
                  Insert: {
                    "actor_id"?: string | null,"attachment_path"?: string | null,"created_at"?: string,"id"?: string,"note"?: string,"order_id": string,"status": Database["public"]['Enums']["order_status"]
                  }
                  Update: {
                    "actor_id"?: string | null,"attachment_path"?: string | null,"created_at"?: string,"id"?: string,"note"?: string,"order_id"?: string,"status"?: Database["public"]['Enums']["order_status"]
                  }
                  Relationships: [
                    {
      foreignKeyName: "order_events_actor_id_fkey"
      columns: ["actor_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "order_events_order_id_fkey"
      columns: ["order_id"]
isOneToOne: false
      referencedRelation: "orders"
      referencedColumns: ["id"]
    }
                  ]
                },"orders": {
                  Row: {
                    "bl_number": string | null,"buyer_company_id": string,"conversation_id": string,"created_at": string,"id": string,"number": string,"paid_usd": number,"quote_id": string,"status": Database["public"]['Enums']["order_status"],"supplier_company_id": string,"total_usd": number,"updated_at": string,"vessel": string | null
                  }
                  Insert: {
                    "bl_number"?: string | null,"buyer_company_id": string,"conversation_id": string,"created_at"?: string,"id"?: string,"number": string,"paid_usd"?: number,"quote_id": string,"status"?: Database["public"]['Enums']["order_status"],"supplier_company_id": string,"total_usd": number,"updated_at"?: string,"vessel"?: string | null
                  }
                  Update: {
                    "bl_number"?: string | null,"buyer_company_id"?: string,"conversation_id"?: string,"created_at"?: string,"id"?: string,"number"?: string,"paid_usd"?: number,"quote_id"?: string,"status"?: Database["public"]['Enums']["order_status"],"supplier_company_id"?: string,"total_usd"?: number,"updated_at"?: string,"vessel"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "orders_buyer_company_id_fkey"
      columns: ["buyer_company_id"]
isOneToOne: false
      referencedRelation: "admin_verification_queue"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "orders_buyer_company_id_fkey"
      columns: ["buyer_company_id"]
isOneToOne: false
      referencedRelation: "companies"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "orders_buyer_company_id_fkey"
      columns: ["buyer_company_id"]
isOneToOne: false
      referencedRelation: "supplier_directory"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "orders_conversation_id_fkey"
      columns: ["conversation_id"]
isOneToOne: false
      referencedRelation: "conversations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "orders_quote_id_fkey"
      columns: ["quote_id"]
isOneToOne: true
      referencedRelation: "quotes"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "orders_supplier_company_id_fkey"
      columns: ["supplier_company_id"]
isOneToOne: false
      referencedRelation: "admin_verification_queue"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "orders_supplier_company_id_fkey"
      columns: ["supplier_company_id"]
isOneToOne: false
      referencedRelation: "companies"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "orders_supplier_company_id_fkey"
      columns: ["supplier_company_id"]
isOneToOne: false
      referencedRelation: "supplier_directory"
      referencedColumns: ["id"]
    }
                  ]
                },"payments": {
                  Row: {
                    "amount_usd": number,"confirmed_at": string | null,"confirmed_by": string | null,"id": string,"method": Database["public"]['Enums']["payment_method"],"order_id": string,"proof_path": string | null,"reference": string,"reported_at": string,"reported_by": string
                  }
                  Insert: {
                    "amount_usd": number,"confirmed_at"?: string | null,"confirmed_by"?: string | null,"id"?: string,"method": Database["public"]['Enums']["payment_method"],"order_id": string,"proof_path"?: string | null,"reference"?: string,"reported_at"?: string,"reported_by": string
                  }
                  Update: {
                    "amount_usd"?: number,"confirmed_at"?: string | null,"confirmed_by"?: string | null,"id"?: string,"method"?: Database["public"]['Enums']["payment_method"],"order_id"?: string,"proof_path"?: string | null,"reference"?: string,"reported_at"?: string,"reported_by"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "payments_confirmed_by_fkey"
      columns: ["confirmed_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "payments_order_id_fkey"
      columns: ["order_id"]
isOneToOne: false
      referencedRelation: "orders"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "payments_reported_by_fkey"
      columns: ["reported_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    }
                  ]
                },"ports": {
                  Row: {
                    "code": string,"country": string,"lat": number | null,"lng": number | null,"name": string,"role": Database["public"]['Enums']["port_role"],"sort": number
                  }
                  Insert: {
                    "code": string,"country": string,"lat"?: number | null,"lng"?: number | null,"name": string,"role": Database["public"]['Enums']["port_role"],"sort"?: number
                  }
                  Update: {
                    "code"?: string,"country"?: string,"lat"?: number | null,"lng"?: number | null,"name"?: string,"role"?: Database["public"]['Enums']["port_role"],"sort"?: number
                  }
                  Relationships: [
                    
                  ]
                },"price_tiers": {
                  Row: {
                    "min_qty": number,"product_id": string,"unit_price_usd": number
                  }
                  Insert: {
                    "min_qty": number,"product_id": string,"unit_price_usd": number
                  }
                  Update: {
                    "min_qty"?: number,"product_id"?: string,"unit_price_usd"?: number
                  }
                  Relationships: [
                    {
      foreignKeyName: "price_tiers_product_id_fkey"
      columns: ["product_id"]
isOneToOne: false
      referencedRelation: "products"
      referencedColumns: ["id"]
    }
                  ]
                },"product_images": {
                  Row: {
                    "credit": Json | null,"id": string,"path": string,"product_id": string,"sort": number
                  }
                  Insert: {
                    "credit"?: Json | null,"id"?: string,"path": string,"product_id": string,"sort"?: number
                  }
                  Update: {
                    "credit"?: Json | null,"id"?: string,"path"?: string,"product_id"?: string,"sort"?: number
                  }
                  Relationships: [
                    {
      foreignKeyName: "product_images_product_id_fkey"
      columns: ["product_id"]
isOneToOne: false
      referencedRelation: "products"
      referencedColumns: ["id"]
    }
                  ]
                },"products": {
                  Row: {
                    "carton_cbm": number | null,"carton_kg": number | null,"category_id": string,"company_id": string,"created_at": string,"description": NonNullable<Json>,"fob_port": string,"hs_code": string | null,"id": string,"lead_time_days": number,"moq": number,"sample_available": boolean,"search": unknown,"slug": string,"specs": NonNullable<Json>,"status": Database["public"]['Enums']["product_status"],"title": NonNullable<Json>,"unit": string,"units_per_carton": number | null,"updated_at": string
                  }
                  Insert: {
                    "carton_cbm"?: number | null,"carton_kg"?: number | null,"category_id": string,"company_id": string,"created_at"?: string,"description"?: NonNullable<Json>,"fob_port": string,"hs_code"?: string | null,"id"?: string,"lead_time_days": number,"moq": number,"sample_available"?: boolean,"search"?: unknown,"slug": string,"specs"?: NonNullable<Json>,"status"?: Database["public"]['Enums']["product_status"],"title": NonNullable<Json>,"unit"?: string,"units_per_carton"?: number | null,"updated_at"?: string
                  }
                  Update: {
                    "carton_cbm"?: number | null,"carton_kg"?: number | null,"category_id"?: string,"company_id"?: string,"created_at"?: string,"description"?: NonNullable<Json>,"fob_port"?: string,"hs_code"?: string | null,"id"?: string,"lead_time_days"?: number,"moq"?: number,"sample_available"?: boolean,"search"?: unknown,"slug"?: string,"specs"?: NonNullable<Json>,"status"?: Database["public"]['Enums']["product_status"],"title"?: NonNullable<Json>,"unit"?: string,"units_per_carton"?: number | null,"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "products_category_id_fkey"
      columns: ["category_id"]
isOneToOne: false
      referencedRelation: "categories"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "products_company_id_fkey"
      columns: ["company_id"]
isOneToOne: false
      referencedRelation: "admin_verification_queue"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "products_company_id_fkey"
      columns: ["company_id"]
isOneToOne: false
      referencedRelation: "companies"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "products_company_id_fkey"
      columns: ["company_id"]
isOneToOne: false
      referencedRelation: "supplier_directory"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "products_fob_port_fkey"
      columns: ["fob_port"]
isOneToOne: false
      referencedRelation: "ports"
      referencedColumns: ["code"]
    }
                  ]
                },"profiles": {
                  Row: {
                    "created_at": string,"data_saver": boolean,"full_name": string,"id": string,"locale": string,"phone": string | null,"role": Database["public"]['Enums']["account_role"],"whatsapp": string | null
                  }
                  Insert: {
                    "created_at"?: string,"data_saver"?: boolean,"full_name"?: string,"id": string,"locale"?: string,"phone"?: string | null,"role": Database["public"]['Enums']["account_role"],"whatsapp"?: string | null
                  }
                  Update: {
                    "created_at"?: string,"data_saver"?: boolean,"full_name"?: string,"id"?: string,"locale"?: string,"phone"?: string | null,"role"?: Database["public"]['Enums']["account_role"],"whatsapp"?: string | null
                  }
                  Relationships: [
                    
                  ]
                },"quote_items": {
                  Row: {
                    "cbm": number,"description": string,"id": string,"product_id": string | null,"qty": number,"quote_id": string,"sort": number,"unit": string,"unit_price_usd": number
                  }
                  Insert: {
                    "cbm"?: number,"description": string,"id"?: string,"product_id"?: string | null,"qty": number,"quote_id": string,"sort"?: number,"unit"?: string,"unit_price_usd": number
                  }
                  Update: {
                    "cbm"?: number,"description"?: string,"id"?: string,"product_id"?: string | null,"qty"?: number,"quote_id"?: string,"sort"?: number,"unit"?: string,"unit_price_usd"?: number
                  }
                  Relationships: [
                    {
      foreignKeyName: "quote_items_product_id_fkey"
      columns: ["product_id"]
isOneToOne: false
      referencedRelation: "products"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "quote_items_quote_id_fkey"
      columns: ["quote_id"]
isOneToOne: false
      referencedRelation: "quotes"
      referencedColumns: ["id"]
    }
                  ]
                },"quotes": {
                  Row: {
                    "buyer_company_id": string,"conversation_id": string,"created_at": string,"dest_port": string | null,"freight_usd": number,"id": string,"incoterm": Database["public"]['Enums']["incoterm"],"lead_time_days": number,"notes": string,"origin_port": string,"payment_terms": string,"responded_at": string | null,"rfq_id": string | null,"status": Database["public"]['Enums']["quote_status"],"supplier_company_id": string,"total_cbm": number,"total_usd": number,"valid_until": string
                  }
                  Insert: {
                    "buyer_company_id": string,"conversation_id": string,"created_at"?: string,"dest_port"?: string | null,"freight_usd"?: number,"id"?: string,"incoterm"?: Database["public"]['Enums']["incoterm"],"lead_time_days": number,"notes"?: string,"origin_port": string,"payment_terms"?: string,"responded_at"?: string | null,"rfq_id"?: string | null,"status"?: Database["public"]['Enums']["quote_status"],"supplier_company_id": string,"total_cbm"?: number,"total_usd"?: number,"valid_until": string
                  }
                  Update: {
                    "buyer_company_id"?: string,"conversation_id"?: string,"created_at"?: string,"dest_port"?: string | null,"freight_usd"?: number,"id"?: string,"incoterm"?: Database["public"]['Enums']["incoterm"],"lead_time_days"?: number,"notes"?: string,"origin_port"?: string,"payment_terms"?: string,"responded_at"?: string | null,"rfq_id"?: string | null,"status"?: Database["public"]['Enums']["quote_status"],"supplier_company_id"?: string,"total_cbm"?: number,"total_usd"?: number,"valid_until"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "quotes_buyer_company_id_fkey"
      columns: ["buyer_company_id"]
isOneToOne: false
      referencedRelation: "admin_verification_queue"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "quotes_buyer_company_id_fkey"
      columns: ["buyer_company_id"]
isOneToOne: false
      referencedRelation: "companies"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "quotes_buyer_company_id_fkey"
      columns: ["buyer_company_id"]
isOneToOne: false
      referencedRelation: "supplier_directory"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "quotes_conversation_id_fkey"
      columns: ["conversation_id"]
isOneToOne: false
      referencedRelation: "conversations"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "quotes_dest_port_fkey"
      columns: ["dest_port"]
isOneToOne: false
      referencedRelation: "ports"
      referencedColumns: ["code"]
    },{
      foreignKeyName: "quotes_origin_port_fkey"
      columns: ["origin_port"]
isOneToOne: false
      referencedRelation: "ports"
      referencedColumns: ["code"]
    },{
      foreignKeyName: "quotes_rfq_id_fkey"
      columns: ["rfq_id"]
isOneToOne: false
      referencedRelation: "rfq_board"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "quotes_rfq_id_fkey"
      columns: ["rfq_id"]
isOneToOne: false
      referencedRelation: "rfqs"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "quotes_supplier_company_id_fkey"
      columns: ["supplier_company_id"]
isOneToOne: false
      referencedRelation: "admin_verification_queue"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "quotes_supplier_company_id_fkey"
      columns: ["supplier_company_id"]
isOneToOne: false
      referencedRelation: "companies"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "quotes_supplier_company_id_fkey"
      columns: ["supplier_company_id"]
isOneToOne: false
      referencedRelation: "supplier_directory"
      referencedColumns: ["id"]
    }
                  ]
                },"reviews": {
                  Row: {
                    "buyer_company_id": string,"comment": string,"created_at": string,"order_id": string,"rating": number,"supplier_company_id": string
                  }
                  Insert: {
                    "buyer_company_id": string,"comment"?: string,"created_at"?: string,"order_id": string,"rating": number,"supplier_company_id": string
                  }
                  Update: {
                    "buyer_company_id"?: string,"comment"?: string,"created_at"?: string,"order_id"?: string,"rating"?: number,"supplier_company_id"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "reviews_buyer_company_id_fkey"
      columns: ["buyer_company_id"]
isOneToOne: false
      referencedRelation: "admin_verification_queue"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "reviews_buyer_company_id_fkey"
      columns: ["buyer_company_id"]
isOneToOne: false
      referencedRelation: "companies"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "reviews_buyer_company_id_fkey"
      columns: ["buyer_company_id"]
isOneToOne: false
      referencedRelation: "supplier_directory"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "reviews_order_id_fkey"
      columns: ["order_id"]
isOneToOne: true
      referencedRelation: "orders"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "reviews_supplier_company_id_fkey"
      columns: ["supplier_company_id"]
isOneToOne: false
      referencedRelation: "admin_verification_queue"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "reviews_supplier_company_id_fkey"
      columns: ["supplier_company_id"]
isOneToOne: false
      referencedRelation: "companies"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "reviews_supplier_company_id_fkey"
      columns: ["supplier_company_id"]
isOneToOne: false
      referencedRelation: "supplier_directory"
      referencedColumns: ["id"]
    }
                  ]
                },"rfqs": {
                  Row: {
                    "buyer_company_id": string,"category_id": string | null,"created_at": string,"dest_port": string,"details": string,"expires_at": string,"id": string,"lang": string,"needed_by": string | null,"qty": number,"quote_count": number,"status": Database["public"]['Enums']["rfq_status"],"target_price_usd": number | null,"title": string,"translations": NonNullable<Json>,"unit": string
                  }
                  Insert: {
                    "buyer_company_id": string,"category_id"?: string | null,"created_at"?: string,"dest_port": string,"details"?: string,"expires_at"?: string,"id"?: string,"lang"?: string,"needed_by"?: string | null,"qty": number,"quote_count"?: number,"status"?: Database["public"]['Enums']["rfq_status"],"target_price_usd"?: number | null,"title": string,"translations"?: NonNullable<Json>,"unit"?: string
                  }
                  Update: {
                    "buyer_company_id"?: string,"category_id"?: string | null,"created_at"?: string,"dest_port"?: string,"details"?: string,"expires_at"?: string,"id"?: string,"lang"?: string,"needed_by"?: string | null,"qty"?: number,"quote_count"?: number,"status"?: Database["public"]['Enums']["rfq_status"],"target_price_usd"?: number | null,"title"?: string,"translations"?: NonNullable<Json>,"unit"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "rfqs_buyer_company_id_fkey"
      columns: ["buyer_company_id"]
isOneToOne: false
      referencedRelation: "admin_verification_queue"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "rfqs_buyer_company_id_fkey"
      columns: ["buyer_company_id"]
isOneToOne: false
      referencedRelation: "companies"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "rfqs_buyer_company_id_fkey"
      columns: ["buyer_company_id"]
isOneToOne: false
      referencedRelation: "supplier_directory"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "rfqs_category_id_fkey"
      columns: ["category_id"]
isOneToOne: false
      referencedRelation: "categories"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "rfqs_dest_port_fkey"
      columns: ["dest_port"]
isOneToOne: false
      referencedRelation: "ports"
      referencedColumns: ["code"]
    }
                  ]
                }
          }
          Views: {
            "admin_verification_queue": {
                  Row: {
                    "about": Json | null,"active_product_count": number | null,"address": string | null,"admin_note": string | null,"certifications": (string)[] | null,"city": string | null,"country": string | null,"created_at": string | null,"employees_range": string | null,"export_since": number | null,"founded_year": number | null,"id": string | null,"kind": Database["public"]['Enums']["company_kind"] | null,"legal_name": string | null,"logo_path": string | null,"main_port": string | null,"name": string | null,"owner_email": string | null,"owner_name": string | null,"owner_phone": string | null,"product_count": number | null,"region": string | null,"slug": string | null,"tax_id": string | null,"verification": Database["public"]['Enums']["verification_status"] | null,"verification_request_note": string | null,"verification_requested_at": string | null,"verified_at": string | null,"website": string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "companies_main_port_fkey"
      columns: ["main_port"]
isOneToOne: false
      referencedRelation: "ports"
      referencedColumns: ["code"]
    }
                  ]
                },"rfq_board": {
                  Row: {
                    "buyer_region": string | null,"buyer_verified": boolean | null,"category_id": string | null,"category_name": Json | null,"category_slug": string | null,"created_at": string | null,"dest_port": string | null,"details": string | null,"expires_at": string | null,"id": string | null,"is_mine": boolean | null,"lang": string | null,"needed_by": string | null,"qty": number | null,"quote_count": number | null,"quoted_by_me": boolean | null,"target_price_usd": number | null,"title": string | null,"translations": Json | null,"unit": string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "rfqs_category_id_fkey"
      columns: ["category_id"]
isOneToOne: false
      referencedRelation: "categories"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "rfqs_dest_port_fkey"
      columns: ["dest_port"]
isOneToOne: false
      referencedRelation: "ports"
      referencedColumns: ["code"]
    }
                  ]
                },"supplier_directory": {
                  Row: {
                    "about": Json | null,"avg_response_minutes": number | null,"category_slugs": (string)[] | null,"certifications": (string)[] | null,"city": string | null,"cover_path": string | null,"created_at": string | null,"employees_range": string | null,"export_since": number | null,"founded_year": number | null,"id": string | null,"logo_path": string | null,"main_port": string | null,"min_lead_time_days": number | null,"name": string | null,"product_count": number | null,"rating_avg": number | null,"rating_count": number | null,"region": string | null,"slug": string | null,"verification": Database["public"]['Enums']["verification_status"] | null,"verified_at": string | null,"website": string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "companies_main_port_fkey"
      columns: ["main_port"]
isOneToOne: false
      referencedRelation: "ports"
      referencedColumns: ["code"]
    }
                  ]
                },"supplier_reviews": {
                  Row: {
                    "buyer_region": string | null,"comment": string | null,"created_at": string | null,"id": string | null,"rating": number | null,"supplier_company_id": string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "reviews_order_id_fkey"
      columns: ["id"]
isOneToOne: true
      referencedRelation: "orders"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "reviews_supplier_company_id_fkey"
      columns: ["supplier_company_id"]
isOneToOne: false
      referencedRelation: "admin_verification_queue"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "reviews_supplier_company_id_fkey"
      columns: ["supplier_company_id"]
isOneToOne: false
      referencedRelation: "companies"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "reviews_supplier_company_id_fkey"
      columns: ["supplier_company_id"]
isOneToOne: false
      referencedRelation: "supplier_directory"
      referencedColumns: ["id"]
    }
                  ]
                }
          }
          Functions: {
            "admin_overview":
{ Args: Record<PropertyKey, never>; Returns: Json
                           },
"admin_set_verification":
{ Args: { "p_company": string,"p_note"?: string,"p_status": Database["public"]['Enums']["verification_status"] }; Returns: undefined
                           },
"advance_order":
{ Args: { "p_attachment_path"?: string,"p_bl_number"?: string,"p_note"?: string,"p_order": string,"p_status": Database["public"]['Enums']["order_status"],"p_vessel"?: string }; Returns: undefined
                           },
"complete_onboarding":
{ Args: { "p_city"?: string,"p_company_name": string,"p_full_name": string,"p_locale"?: string,"p_phone"?: string,"p_region"?: string,"p_role": string }; Returns: string
                           },
"confirm_payment":
{ Args: { "p_payment": string }; Returns: undefined
                           },
"current_account_role":
{ Args: Record<PropertyKey, never>; Returns: Database["public"]['Enums']["account_role"]
                           },
"current_company_id":
{ Args: Record<PropertyKey, never>; Returns: string
                           },
"current_company_kind":
{ Args: Record<PropertyKey, never>; Returns: Database["public"]['Enums']["company_kind"]
                           },
"estimate_landed_cost":
{ Args: { "p_dest_port"?: string,"p_product": string,"p_qty"?: number }; Returns: Json
                           },
"is_admin":
{ Args: Record<PropertyKey, never>; Returns: boolean
                           },
"l10n":
{ Args: { "p_lang"?: string,"p_value": Json }; Returns: string
                           },
"list_products":
{ Args: { "p_category"?: string,"p_dest_port"?: string,"p_ids"?: (string)[],"p_limit"?: number,"p_offset"?: number,"p_query"?: string,"p_sort"?: string,"p_supplier"?: string }; Returns: {
              "category_id": string,"category_slug": string,"company_avg_response_minutes": number,"company_id": string,"company_name": string,"company_region": string,"company_slug": string,"company_verification": Database["public"]['Enums']["verification_status"],"created_at": string,"dest_port": string,"duty_confidence": string,"fob_port": string,"freight_included": boolean,"id": string,"image_path": string,"landed_unit_usd": number,"lead_time_days": number,"moq": number,"price_best_usd": number,"price_moq_usd": number,"rank": number,"sample_available": boolean,"slug": string,"title": Json,"total_count": number,"transit_days": number,"unit": string
            }[]
                           },
"mark_conversation_read":
{ Args: { "p_conversation": string }; Returns: undefined
                           },
"my_context":
{ Args: Record<PropertyKey, never>; Returns: Json
                           },
"product_detail":
{ Args: { "p_dest_port"?: string,"p_slug": string }; Returns: Json
                           },
"reference_data":
{ Args: Record<PropertyKey, never>; Returns: Json
                           },
"refresh_conversation_stats":
{ Args: { "p_conversation"?: string }; Returns: number
                           },
"report_payment":
{ Args: { "p_amount_usd": number,"p_method": Database["public"]['Enums']["payment_method"],"p_order": string,"p_proof_path"?: string,"p_reference"?: string }; Returns: string
                           },
"request_verification":
{ Args: { "p_note"?: string }; Returns: undefined
                           },
"resolve_duty":
{ Args: { "p_category"?: string,"p_hs_code": string }; Returns: Json
                           },
"respond_quote":
{ Args: { "p_accept": boolean,"p_quote": string }; Returns: string
                           },
"run_maintenance":
{ Args: Record<PropertyKey, never>; Returns: Json
                           },
"save_product":
{ Args: { "p_id": string,"p_images"?: Json,"p_product": Json,"p_tiers"?: Json }; Returns: Json
                           },
"send_message":
{ Args: { "p_attachment_meta"?: Json,"p_attachment_path"?: string,"p_body": string,"p_client_id": string,"p_conversation": string,"p_kind"?: Database["public"]['Enums']["message_kind"],"p_lang": string,"p_product"?: string,"p_rfq"?: string }; Returns: {
              "attachment_meta": Json | null,
"attachment_path": string | null,
"body": string,
"client_id": string,
"conversation_id": string,
"created_at": string,
"id": string,
"kind": Database["public"]['Enums']["message_kind"],
"lang": string | null,
"product_id": string | null,
"quote_id": string | null,
"rfq_id": string | null,
"sender_id": string | null,
"system_event": string | null,
"translations": NonNullable<Json>
            }
                          SetofOptions: {
        from: "*"
        to: "messages"
        isOneToOne: true
        isSetofReturn: false
      } },
"send_quote":
{ Args: { "p_conversation": string,"p_items": Json,"p_quote": Json }; Returns: string
                           },
"start_conversation":
{ Args: { "p_supplier_company": string }; Returns: string
                           },
"start_conversation_from_rfq":
{ Args: { "p_rfq": string }; Returns: string
                           },
"submit_review":
{ Args: { "p_comment"?: string,"p_order": string,"p_rating": number }; Returns: undefined
                           },
"withdraw_quote":
{ Args: { "p_quote": string }; Returns: undefined
                           }
          }
          Enums: {
            "account_role": "buyer"|"supplier"|"admin","company_kind": "buyer"|"supplier","incoterm": "EXW"|"FOB"|"CFR"|"CIF","message_kind": "text"|"image"|"file"|"product"|"rfq"|"quote"|"system","order_status": "confirmed"|"proforma_sent"|"payment_reported"|"payment_confirmed"|"in_production"|"ready_to_ship"|"shipped"|"in_customs"|"delivered"|"cancelled","payment_method": "zelle"|"usdt"|"wire"|"cash_usd"|"other","port_role": "origin"|"destination","product_status": "draft"|"active"|"paused","quote_status": "sent"|"accepted"|"declined"|"withdrawn"|"expired","rfq_status": "open"|"awarded"|"closed"|"expired","verification_status": "none"|"pending"|"verified"|"rejected"
          }
          CompositeTypes: {
            [_ in never]: never
          }
        }
}

type DatabaseWithoutInternals = Omit<Database, '__InternalSupabase'>

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
  ? (DefaultSchema["Tables"] & DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
      Row: infer R
    }
    ? R
    : never
  : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
  ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
      Insert: infer I
    }
    ? I
    : never
  : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
  ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
      Update: infer U
    }
    ? U
    : never
  : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never = never
> = DefaultSchemaEnumNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
  ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
  : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never = never
> = PublicCompositeTypeNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
  ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
  : never

export const Constants = {
  "graphql_public": {
          Enums: {
            
          }
        },"public": {
          Enums: {
            "account_role": ["buyer", "supplier", "admin"],"company_kind": ["buyer", "supplier"],"incoterm": ["EXW", "FOB", "CFR", "CIF"],"message_kind": ["text", "image", "file", "product", "rfq", "quote", "system"],"order_status": ["confirmed", "proforma_sent", "payment_reported", "payment_confirmed", "in_production", "ready_to_ship", "shipped", "in_customs", "delivered", "cancelled"],"payment_method": ["zelle", "usdt", "wire", "cash_usd", "other"],"port_role": ["origin", "destination"],"product_status": ["draft", "active", "paused"],"quote_status": ["sent", "accepted", "declined", "withdrawn", "expired"],"rfq_status": ["open", "awarded", "closed", "expired"],"verification_status": ["none", "pending", "verified", "rejected"]
          }
        }
} as const
