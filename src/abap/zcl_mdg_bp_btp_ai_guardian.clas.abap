class ZCL_MDG_BP_BTP_AI_GUARDIAN definition
  public
  final
  create public .

public section.

  interfaces IF_BADI_INTERFACE .
  interfaces IF_EX_USMD_RULE_SERVICE2 .
protected section.
private section.

  types:
    begin of ty_existing_bp,
      bp_id type string,
      name  type string,
      sort1 type string,
      sort2 type string,
    end of ty_existing_bp .
  types:
    ty_t_existing_bp type standard table of ty_existing_bp with default key .
  types:
    begin of ty_bp_row,
      partner   type but000-partner,
      name_org1 type but000-name_org1,
      bu_sort1  type but000-bu_sort1,
      bu_sort2  type but000-bu_sort2,
      chdat     type but000-chdat,
      crdat     type but000-crdat,
    end of ty_bp_row .
  types:
    ty_t_bp_row type standard table of ty_bp_row with default key .
  types:
    begin of ty_btp_request,
      cr_type         type string,
      bp_id           type string,
      bp_type         type string,
      name_org1       type string,
      name_org2       type string,
      search_term1    type string,
      search_term2    type string,
      street          type string,
      house_num       type string,
      street_suppl1   type string,
      street_suppl2   type string,
      postal_code     type string,
      city            type string,
      country         type string,
      region          type string,
      tax_type        type string,
      tax_number      type string,
      tax_number_long type string,
      existing_bps    type ty_t_existing_bp,
    end of ty_btp_request .
  types:
    begin of ty_btp_response,
      vat_status          type string,
      vat_number          type string,
      vat_country         type string,
      vat_official_name   type string,
      derived_tax_type    type string,
      derived_tax_num     type string,
      addr_status         type string,
      derived_street      type string,
      derived_house_num   type string,
      derived_str_suppl1  type string,
      derived_postal_code type string,
      derived_city        type string,
      derived_country     type string,
      derived_region      type string,
      derived_name_org1   type string,
      derived_bu_sort1    type string,
      derived_bu_sort2    type string,
      dup_status          type string,
      dup_score           type string,
      dup_bp_id           type string,
      dup_bp_name         type string,
    end of ty_btp_response .
  types:
    begin of ty_bp_data,
      bp_header type string,
      bu_type   type string,
      name_org1 type string,
      name_org2 type string,
      bu_sort1  type string,
      bu_sort2  type string,
      addrno    type string,
      ad_nation type string,
      name1     type string,
      street    type string,
      house_nr1 type string,
      strsuppl1 type string,
      strsuppl2 type string,
      post_cod1 type string,
      city1     type string,
      ref_posta type string,
      rfe_post  type string,
      tax_type  type string,
      taxnum    type string,
      taxnumxl  type string,
      has_postal type abap_bool,
      has_hook   type abap_bool,
    end of ty_bp_data .
  types:
    begin of ty_change,
      fieldname type usmd_fieldname,
      value     type string,
    end of ty_change .
  types:
    ty_t_change type standard table of ty_change with default key .
  types:
    begin of ty_cache,
      hash     type string,
      kind     type c length 1,
      response type string,
      datum    type d,
      uzeit    type t,
    end of ty_cache .
  types:
    ty_t_cache type standard table of ty_cache with default key .

  constants gc_cr_zbp1p1 type usmd_crequest_type value 'ZBP1P1' ##NO_TEXT.
  constants gc_cr_zsuf1p1 type usmd_crequest_type value 'ZSUF1P1' ##NO_TEXT.
  constants gc_cr_zcuf1p1 type usmd_crequest_type value 'ZCUF1P1' ##NO_TEXT.
  constants gc_entity_header type usmd_entity value 'BP_HEADER' ##NO_TEXT.
  constants gc_entity_centrl type usmd_entity value 'BP_CENTRL' ##NO_TEXT.
  constants gc_entity_postal type usmd_entity value 'AD_POSTAL' ##NO_TEXT.
  constants gc_entity_taxnum type usmd_entity value 'BP_TAXNUM' ##NO_TEXT.
  constants gc_entity_name_o type usmd_entity value 'AD_NAME_O' ##NO_TEXT.
  "! Address number entity (key-only) and BP-to-address hook entity (see CL_BS_API_ADDRESS_MDG_BP constructor)
  constants gc_entity_addrno type usmd_entity value 'ADDRNO' ##NO_TEXT.
  constants gc_entity_addr type usmd_entity value 'BP_ADDR' ##NO_TEXT.
  "! ABAP memory id of the per-session derivation cache
  constants gc_mem_id type c length 30 value 'ZMDG_BP_AI_GUARD_CACHE' ##NO_TEXT.
  "! Cache entry kinds: R = replay cached response, S = skip (state after our own write)
  constants gc_cache_response type c length 1 value 'R' ##NO_TEXT.
  constants gc_cache_skip type c length 1 value 'S' ##NO_TEXT.
  "! State of the address on screen after write_derived
  constants gc_addr_ok type string value 'OK' ##NO_TEXT.
  constants gc_addr_failed type string value 'FAILED' ##NO_TEXT.
  "! Address derived, but no ADDRNO is in process in the change request (Address UIBB blank)
  constants gc_addr_missing type string value 'MISSING' ##NO_TEXT.
  "! Maximum number of BUT000 duplicate candidates sent to the service
  constants gc_max_candidates type i value 25 ##NO_TEXT.
  "! Length of BP_TAXNUM-TAXNUM (DFKKBPTAXNUM-TAXNUM, BPTAXNUM); longer numbers go to TAXNUMXL
  constants gc_taxnum_length type i value 20 ##NO_TEXT.
  constants gc_destination type c length 30 value 'BTP_MDG_BP_AI' ##NO_TEXT.
  constants gc_url type string value 'https://hassle-circus-tigress.ngrok-free.dev/webhook/api/v1/validate-bp' ##NO_TEXT.
  "! Fallback message carrier: generic message 00/001 (&1&2&3&4...), texts are built in GET_TEMPLATE
  constants gc_msgid type symsgid value '00' ##NO_TEXT.
  constants gc_msgno type symsgno value '001' ##NO_TEXT.

  "! Test injection: simulated change request type (also disables the live HTTP call)
  data mv_test_cr_type type usmd_crequest_type .
  "! Test injection: mock BTP JSON response (used instead of the live HTTP call)
  data mv_test_json_response type string .
  "! Test support: JSON of the last request sent (only filled when the mock response is used)
  data mv_test_last_request type string .
  "! Number of service calls (live or mocked) made by this instance
  data mv_service_calls type i .
  "! Lifetime of a cache entry in seconds (Pass 2 of a roundtrip follows Pass 1 immediately)
  data mv_cache_ttl type i value 10 ##NO_TEXT.

  methods get_cr_type
    returning
      value(rv_cr_type) type usmd_crequest_type .
  methods is_target_cr_type
    importing
      !iv_cr_type type usmd_crequest_type
    returning
      value(rv_target) type abap_bool .
  methods get_value
    importing
      !is_row type any
      !iv_name type csequence
    returning
      value(rv_value) type string .
  methods read_entity
    importing
      !io_model type ref to if_usmd_model_ext
      !io_changed_data type ref to if_usmd_delta_buffer_read
      !iv_entity type usmd_entity
      !iv_bp type string optional
    returning
      value(rr_data) type ref to data .
  methods read_bp_data
    importing
      !io_model type ref to if_usmd_model_ext
      !io_changed_data type ref to if_usmd_delta_buffer_read
    returning
      value(rs_bp) type ty_bp_data .
  methods build_request
    importing
      !iv_cr_type type usmd_crequest_type
      !is_bp type ty_bp_data
    returning
      value(rs_request) type ty_btp_request .
  methods call_btp_service
    importing
      !iv_request type string
    returning
      value(rv_response) type string .
  methods add_change
    importing
      !iv_field type usmd_fieldname
      !iv_new type string
      !iv_cur type string
    changing
      !ct_change type ty_t_change .
  methods write_entity
    importing
      !io_write_data type ref to if_usmd_delta_buffer_write
      !iv_entity type usmd_entity
      !it_key type ty_t_change
      !it_change type ty_t_change
      !iv_key_only type abap_bool default abap_false
    changing
      !ct_message type usmd_t_message
    returning
      value(rv_ok) type abap_bool .
  methods write_derived
    importing
      !io_write_data type ref to if_usmd_delta_buffer_write
      !is_bp type ty_bp_data
      !is_resp type ty_btp_response
    exporting
      !ev_addr_state type string
      !ev_tax_written type abap_bool
    changing
      !ct_message type usmd_t_message .
  "! Tax category + tax number the service derived (own fields, else the validated VAT number)
  methods get_derived_tax
    importing
      !is_resp type ty_btp_response
    exporting
      !ev_type type string
      !ev_num type string .
  methods read_address_number
    importing
      !io_model type ref to if_usmd_model_ext
      !io_changed_data type ref to if_usmd_delta_buffer_read
      !iv_bp type string
    exporting
      !ev_addrno type string
      !ev_hooked type abap_bool .
  methods build_acronym_pattern
    importing
      !iv_word type string
    returning
      value(rv_pattern) type string .
  methods merge_candidates
    importing
      !it_rows type ty_t_bp_row
    changing
      !ct_bps type ty_t_existing_bp .
  methods read_existing_bps_from_but000
    importing
      !iv_name type string
      !iv_sort1 type string optional
      !iv_self type string optional
    returning
      value(rt_bps) type ty_t_existing_bp .
  methods get_request_hash
    importing
      !is_request type ty_btp_request
    returning
      value(rv_hash) type string .
  methods build_post_state
    importing
      !is_bp type ty_bp_data
      !is_resp type ty_btp_response
      !iv_address type abap_bool default abap_true
      !iv_tax type abap_bool default abap_false
    returning
      value(rs_bp) type ty_bp_data .
  methods keep_derived
    importing
      !iv_new type string
    changing
      !cv_cur type string .
  methods cache_load
    returning
      value(rt_cache) type ty_t_cache .
  methods cache_lookup
    importing
      !iv_hash type string
    exporting
      !ev_kind type char1
      !ev_response type string .
  methods cache_store
    importing
      !iv_hash type string
      !iv_kind type char1
      !iv_response type string optional .
  methods clear_cache .
  methods get_template
    importing
      !iv_msgno type symsgno
    returning
      value(rv_text) type string .
  methods add_message
    importing
      !iv_msgty type symsgty
      !iv_msgno type symsgno
      !iv_v1 type string optional
      !iv_v2 type string optional
      !iv_v3 type string optional
      !iv_v4 type string optional
    changing
      !ct_message type usmd_t_message .
  methods add_messages
    importing
      !is_bp type ty_bp_data
      !is_resp type ty_btp_response
      !iv_addr_state type string optional
    changing
      !ct_message type usmd_t_message .
ENDCLASS.



CLASS ZCL_MDG_BP_BTP_AI_GUARDIAN IMPLEMENTATION.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Public Method ZCL_MDG_BP_BTP_AI_GUARDIAN->IF_EX_USMD_RULE_SERVICE2~DERIVE
* +-------------------------------------------------------------------------------------------------+
* | [--->] IO_MODEL                       TYPE REF TO IF_USMD_MODEL_EXT
* | [--->] IO_CHANGED_DATA                TYPE REF TO IF_USMD_DELTA_BUFFER_READ
* | [--->] IO_WRITE_DATA                  TYPE REF TO IF_USMD_DELTA_BUFFER_WRITE
* | [<---] ET_MESSAGE_INFO                TYPE        USMD_T_MESSAGE
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD if_ex_usmd_rule_service2~derive.

    DATA ls_resp  TYPE ty_btp_response.
    DATA lv_resp  TYPE string.
    DATA lv_kind  TYPE char1.
    DATA lv_state TYPE string.
    DATA lv_tax_written TYPE abap_bool.

    CLEAR et_message_info.

    " Only run for the target change request types
    DATA(lv_cr_type) = get_cr_type( ).
    IF is_target_cr_type( lv_cr_type ) = abap_false.
      RETURN.
    ENDIF.

    IF io_changed_data IS NOT BOUND.
      RETURN.
    ENDIF.

    DATA(ls_bp) = read_bp_data( io_model        = io_model
                                io_changed_data = io_changed_data ).

    " Guardrail: nothing worth validating -> no HTTP call
    IF ls_bp-name_org1 IS INITIAL AND ls_bp-name1 IS INITIAL
       AND ls_bp-street IS INITIAL
       AND ls_bp-post_cod1 IS INITIAL AND ls_bp-taxnum IS INITIAL.
      RETURN.
    ENDIF.

    DATA(ls_req) = build_request( iv_cr_type = lv_cr_type
                                  is_bp      = ls_bp ).

    " Issue 2: MDG calls DERIVE a second time in the same roundtrip, after our own write.
    " The request is hashed BEFORE the BUT000 candidates are added, so a cache hit costs no DB read.
    DATA(lv_hash_in) = get_request_hash( ls_req ).
    IF lv_hash_in IS NOT INITIAL.
      cache_lookup( EXPORTING iv_hash     = lv_hash_in
                    IMPORTING ev_kind     = lv_kind
                              ev_response = lv_resp ).
      IF lv_kind = gc_cache_skip.
        " Pass 2: this is the state we wrote ourselves; messages were already given in Pass 1
        RETURN.
      ENDIF.
    ENDIF.

    IF lv_kind <> gc_cache_response.
      CLEAR lv_resp.
      " Issue 3: real duplicate candidates from BUT000
      ls_req-existing_bps = read_existing_bps_from_but000( iv_name  = ls_req-name_org1
                                                           iv_sort1 = ls_req-search_term1
                                                           iv_self  = ls_req-bp_id ).
      DATA(lv_json) = /ui2/cl_json=>serialize( data        = ls_req
                                               pretty_name = /ui2/cl_json=>pretty_mode-low_case ).
      mv_service_calls = mv_service_calls + 1.
      IF mv_test_json_response IS NOT INITIAL.
        mv_test_last_request = lv_json.
        lv_resp = mv_test_json_response.
      ELSE.
        lv_resp = call_btp_service( lv_json ).
      ENDIF.
    ENDIF.

    IF lv_resp IS INITIAL.
      RETURN.
    ENDIF.

    TRY.
        /ui2/cl_json=>deserialize( EXPORTING json        = lv_resp
                                             pretty_name = /ui2/cl_json=>pretty_mode-low_case
                                   CHANGING  data        = ls_resp ).
      CATCH cx_root.
        RETURN.
    ENDTRY.

    TRANSLATE ls_resp-vat_status  TO UPPER CASE.
    TRANSLATE ls_resp-addr_status TO UPPER CASE.
    TRANSLATE ls_resp-dup_status  TO UPPER CASE.

    lv_state = COND #( WHEN ls_bp-has_postal = abap_true THEN gc_addr_ok ).
    IF io_write_data IS BOUND.
      write_derived( EXPORTING io_write_data = io_write_data
                               is_bp         = ls_bp
                               is_resp       = ls_resp
                     IMPORTING ev_addr_state  = lv_state
                               ev_tax_written = lv_tax_written
                     CHANGING  ct_message    = et_message_info ).
    ENDIF.

    add_messages( EXPORTING is_bp         = ls_bp
                            is_resp       = ls_resp
                            iv_addr_state = lv_state
                  CHANGING  ct_message    = et_message_info ).

    " Remember this answer: (1) same input again -> replay, no second call;
    " (2) the state after our own write -> Pass 2 of this roundtrip does nothing
    IF lv_hash_in IS NOT INITIAL.
      cache_store( iv_hash     = lv_hash_in
                   iv_kind     = gc_cache_response
                   iv_response = lv_resp ).
      DATA(lv_hash_out) = get_request_hash(
                            build_request( iv_cr_type = lv_cr_type
                                           is_bp      = build_post_state(
                                                          is_bp      = ls_bp
                                                          is_resp    = ls_resp
                                                          " address fields only when they really are on the screen
                                                          iv_address = xsdbool( lv_state = gc_addr_ok )
                                                          " tax category + number only when BP_TAXNUM was written
                                                          iv_tax     = lv_tax_written ) ) ).
      IF lv_hash_out IS NOT INITIAL AND lv_hash_out <> lv_hash_in.
        cache_store( iv_hash = lv_hash_out
                     iv_kind = gc_cache_skip ).
      ENDIF.
    ENDIF.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->GET_CR_TYPE
* +-------------------------------------------------------------------------------------------------+
* | [<-()] RV_CR_TYPE                     TYPE        USMD_CREQUEST_TYPE
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD get_cr_type.

    rv_cr_type = mv_test_cr_type.
    IF rv_cr_type IS NOT INITIAL.
      RETURN.
    ENDIF.

    TRY.
        cl_usmd_app_context=>get_context( )->get_attributes(
          IMPORTING
            ev_crequest_type = rv_cr_type ).
      CATCH cx_root.
        CLEAR rv_cr_type.
    ENDTRY.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->IS_TARGET_CR_TYPE
* +-------------------------------------------------------------------------------------------------+
* | [--->] IV_CR_TYPE                     TYPE        USMD_CREQUEST_TYPE
* | [<-()] RV_TARGET                      TYPE        ABAP_BOOL
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD is_target_cr_type.

    rv_target = xsdbool( iv_cr_type = gc_cr_zbp1p1
                      OR iv_cr_type = gc_cr_zsuf1p1
                      OR iv_cr_type = gc_cr_zcuf1p1 ).

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->GET_VALUE
* +-------------------------------------------------------------------------------------------------+
* | [--->] IS_ROW                         TYPE        ANY
* | [--->] IV_NAME                        TYPE        CSEQUENCE
* | [<-()] RV_VALUE                       TYPE        STRING
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD get_value.

    FIELD-SYMBOLS <lv_val> TYPE any.

    ASSIGN COMPONENT iv_name OF STRUCTURE is_row TO <lv_val>.
    IF sy-subrc = 0.
      rv_value = <lv_val>.
    ENDIF.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->READ_ENTITY
* +-------------------------------------------------------------------------------------------------+
* | [--->] IO_MODEL                       TYPE REF TO IF_USMD_MODEL_EXT
* | [--->] IO_CHANGED_DATA                TYPE REF TO IF_USMD_DELTA_BUFFER_READ
* | [--->] IV_ENTITY                      TYPE        USMD_ENTITY
* | [--->] IV_BP                          TYPE        STRING(optional)
* | [<-()] RR_DATA                        TYPE REF TO DATA
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD read_entity.

    DATA lr_mod TYPE REF TO data.
    DATA lr_fb  TYPE REF TO data.
    DATA lt_sel TYPE usmd_ts_sel.
    DATA lv_fn  TYPE usmd_fieldname.
    FIELD-SYMBOLS <lt_mod> TYPE ANY TABLE.
    FIELD-SYMBOLS <lt_fb>  TYPE ANY TABLE.

    " 1) changed data of this roundtrip
    TRY.
        io_changed_data->read_data(
          EXPORTING
            i_entity      = iv_entity
            i_struct      = if_usmd_model_ext=>gc_struct_key_attr
          IMPORTING
            er_t_data_mod = lr_mod ).
      CATCH cx_root.
        CLEAR lr_mod.
    ENDTRY.

    IF lr_mod IS BOUND.
      ASSIGN lr_mod->* TO <lt_mod>.
      IF sy-subrc = 0 AND <lt_mod> IS NOT INITIAL.
        rr_data = lr_mod.
        RETURN.
      ENDIF.
    ENDIF.

    " 2) fallback: read the entity from the model when the BP key is known
    IF iv_bp IS INITIAL OR io_model IS NOT BOUND.
      RETURN.
    ENDIF.

    lv_fn = iv_entity.

    TRY.
        io_model->create_data_reference(
          EXPORTING
            i_fieldname = lv_fn
            i_struct    = if_usmd_model_ext=>gc_struct_key_attr
            i_tabtype   = if_usmd_model_ext=>gc_tabtype_standard
          IMPORTING
            er_data     = lr_fb ).
        IF lr_fb IS NOT BOUND.
          RETURN.
        ENDIF.
        ASSIGN lr_fb->* TO <lt_fb>.
        IF sy-subrc <> 0.
          RETURN.
        ENDIF.

        lt_sel = VALUE #( ( fieldname = 'BP_HEADER'
                            sign      = 'I'
                            option    = 'EQ'
                            low       = iv_bp ) ).

        io_model->read_char_value(
          EXPORTING
            i_fieldname = lv_fn
            it_sel      = lt_sel
          IMPORTING
            et_data     = <lt_fb> ).

        IF <lt_fb> IS NOT INITIAL.
          rr_data = lr_fb.
        ENDIF.
      CATCH cx_root.
        CLEAR rr_data.
    ENDTRY.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->READ_BP_DATA
* +-------------------------------------------------------------------------------------------------+
* | [--->] IO_MODEL                       TYPE REF TO IF_USMD_MODEL_EXT
* | [--->] IO_CHANGED_DATA                TYPE REF TO IF_USMD_DELTA_BUFFER_READ
* | [<-()] RS_BP                          TYPE        TY_BP_DATA
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD read_bp_data.

    DATA lr_data  TYPE REF TO data.
    DATA lv_found TYPE abap_bool.
    FIELD-SYMBOLS <lt_data> TYPE ANY TABLE.
    FIELD-SYMBOLS <ls_row>  TYPE any.

    " a) BP_HEADER
    lr_data = read_entity( io_model        = io_model
                           io_changed_data = io_changed_data
                           iv_entity       = gc_entity_header ).
    IF lr_data IS BOUND.
      ASSIGN lr_data->* TO <lt_data>.
      LOOP AT <lt_data> ASSIGNING <ls_row>.
        rs_bp-bp_header = get_value( is_row = <ls_row> iv_name = 'BP_HEADER' ).
        rs_bp-bu_type   = get_value( is_row = <ls_row> iv_name = 'BU_TYPE' ).
        EXIT.
      ENDLOOP.
    ENDIF.

    " b) BP_CENTRL
    CLEAR lr_data.
    lr_data = read_entity( io_model        = io_model
                           io_changed_data = io_changed_data
                           iv_entity       = gc_entity_centrl
                           iv_bp           = rs_bp-bp_header ).
    IF lr_data IS BOUND.
      ASSIGN lr_data->* TO <lt_data>.
      LOOP AT <lt_data> ASSIGNING <ls_row>.
        IF rs_bp-bp_header IS INITIAL.
          rs_bp-bp_header = get_value( is_row = <ls_row> iv_name = 'BP_HEADER' ).
        ENDIF.
        rs_bp-name_org1 = get_value( is_row = <ls_row> iv_name = 'NAME_ORG1' ).
        rs_bp-name_org2 = get_value( is_row = <ls_row> iv_name = 'NAME_ORG2' ).
        rs_bp-bu_sort1  = get_value( is_row = <ls_row> iv_name = 'BU_SORT1' ).
        rs_bp-bu_sort2  = get_value( is_row = <ls_row> iv_name = 'BU_SORT2' ).
        EXIT.
      ENDLOOP.
    ENDIF.

    " c) AD_POSTAL: skip international version 'I' when another row exists
    CLEAR lr_data.
    lr_data = read_entity( io_model        = io_model
                           io_changed_data = io_changed_data
                           iv_entity       = gc_entity_postal
                           iv_bp           = rs_bp-bp_header ).
    IF lr_data IS BOUND.
      ASSIGN lr_data->* TO <lt_data>.
      LOOP AT <lt_data> ASSIGNING <ls_row>.
        DATA(lv_nation) = get_value( is_row = <ls_row> iv_name = 'AD_NATION' ).
        IF lv_found = abap_true AND ( rs_bp-ad_nation <> 'I' OR lv_nation = 'I' ).
          CONTINUE.
        ENDIF.
        lv_found = abap_true.
        IF rs_bp-bp_header IS INITIAL.
          rs_bp-bp_header = get_value( is_row = <ls_row> iv_name = 'BP_HEADER' ).
        ENDIF.
        rs_bp-has_postal = abap_true.
        rs_bp-addrno    = get_value( is_row = <ls_row> iv_name = 'ADDRNO' ).
        rs_bp-ad_nation = lv_nation.
        rs_bp-street    = get_value( is_row = <ls_row> iv_name = 'STREET' ).
        rs_bp-house_nr1 = get_value( is_row = <ls_row> iv_name = 'HOUSE_NR1' ).
        rs_bp-strsuppl1 = get_value( is_row = <ls_row> iv_name = 'STRSUPPL1' ).
        rs_bp-strsuppl2 = get_value( is_row = <ls_row> iv_name = 'STRSUPPL2' ).
        rs_bp-post_cod1 = get_value( is_row = <ls_row> iv_name = 'POST_COD1' ).
        rs_bp-city1     = get_value( is_row = <ls_row> iv_name = 'CITY1' ).
        rs_bp-ref_posta = get_value( is_row = <ls_row> iv_name = 'REF_POSTA' ).
        rs_bp-rfe_post  = get_value( is_row = <ls_row> iv_name = 'RFE_POST' ).
      ENDLOOP.
    ENDIF.

    " c2) Issue 1: no AD_POSTAL row yet -> look for an address number that already exists
    "     (hook entity BP_ADDR first, then entity ADDRNO)
    IF rs_bp-addrno IS INITIAL.
      read_address_number( EXPORTING io_model        = io_model
                                     io_changed_data = io_changed_data
                                     iv_bp           = rs_bp-bp_header
                           IMPORTING ev_addrno       = rs_bp-addrno
                                     ev_hooked       = rs_bp-has_hook ).
    ENDIF.

    " e) AD_NAME_O: NAME1 of the selected address (fallback for NAME_ORG1)
    CLEAR: lr_data, lv_found.
    lr_data = read_entity( io_model        = io_model
                           io_changed_data = io_changed_data
                           iv_entity       = gc_entity_name_o
                           iv_bp           = rs_bp-bp_header ).
    IF lr_data IS BOUND.
      ASSIGN lr_data->* TO <lt_data>.
      LOOP AT <lt_data> ASSIGNING <ls_row>.
        IF rs_bp-addrno IS NOT INITIAL
           AND get_value( is_row = <ls_row> iv_name = 'ADDRNO' ) <> rs_bp-addrno.
          CONTINUE.
        ENDIF.
        IF lv_found = abap_false.
          rs_bp-name1 = get_value( is_row = <ls_row> iv_name = 'NAME1' ).
          lv_found    = abap_true.
        ENDIF.
        IF get_value( is_row = <ls_row> iv_name = 'AD_NATION' ) = rs_bp-ad_nation.
          rs_bp-name1 = get_value( is_row = <ls_row> iv_name = 'NAME1' ).
          EXIT.
        ENDIF.
      ENDLOOP.
    ENDIF.

    " d) BP_TAXNUM: first row that carries a tax number, else first row
    CLEAR lr_data.
    lr_data = read_entity( io_model        = io_model
                           io_changed_data = io_changed_data
                           iv_entity       = gc_entity_taxnum
                           iv_bp           = rs_bp-bp_header ).
    IF lr_data IS BOUND.
      ASSIGN lr_data->* TO <lt_data>.
      LOOP AT <lt_data> ASSIGNING <ls_row>.
        IF rs_bp-bp_header IS INITIAL.
          rs_bp-bp_header = get_value( is_row = <ls_row> iv_name = 'BP_HEADER' ).
        ENDIF.
        rs_bp-tax_type = get_value( is_row = <ls_row> iv_name = 'BP_TX_TYP' ).
        rs_bp-taxnum   = get_value( is_row = <ls_row> iv_name = 'TAXNUM' ).
        rs_bp-taxnumxl = get_value( is_row = <ls_row> iv_name = 'TAXNUMXL' ).
        IF rs_bp-taxnum IS NOT INITIAL.
          EXIT.
        ENDIF.
      ENDLOOP.
    ENDIF.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->BUILD_REQUEST
* +-------------------------------------------------------------------------------------------------+
* | [--->] IV_CR_TYPE                     TYPE        USMD_CREQUEST_TYPE
* | [--->] IS_BP                          TYPE        TY_BP_DATA
* | [<-()] RS_REQUEST                     TYPE        TY_BTP_REQUEST
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD build_request.

    rs_request-cr_type         = iv_cr_type.
    rs_request-bp_id           = is_bp-bp_header.
    rs_request-bp_type         = is_bp-bu_type.
    " NAME1 of AD_NAME_O is the fallback when BP_CENTRL-NAME_ORG1 is initial
    rs_request-name_org1       = COND #( WHEN is_bp-name_org1 IS NOT INITIAL
                                         THEN is_bp-name_org1
                                         ELSE is_bp-name1 ).
    rs_request-name_org2       = is_bp-name_org2.
    rs_request-search_term1    = is_bp-bu_sort1.
    rs_request-search_term2    = is_bp-bu_sort2.
    rs_request-street          = is_bp-street.
    rs_request-house_num       = is_bp-house_nr1.
    rs_request-street_suppl1   = is_bp-strsuppl1.
    rs_request-street_suppl2   = is_bp-strsuppl2.
    rs_request-postal_code     = is_bp-post_cod1.
    rs_request-city            = is_bp-city1.
    rs_request-country         = is_bp-ref_posta.
    rs_request-region          = is_bp-rfe_post.
    rs_request-tax_type        = is_bp-tax_type.
    rs_request-tax_number      = is_bp-taxnum.
    rs_request-tax_number_long = is_bp-taxnumxl.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->CALL_BTP_SERVICE
* +-------------------------------------------------------------------------------------------------+
* | [--->] IV_REQUEST                     TYPE        STRING
* | [<-()] RV_RESPONSE                    TYPE        STRING
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD call_btp_service.

    DATA lo_client TYPE REF TO if_http_client.
    DATA lv_status TYPE i.
    DATA lv_url    TYPE string.

    " 1) RFC/HTTP destination
    cl_http_client=>create_by_destination(
      EXPORTING
        destination = gc_destination
      IMPORTING
        client      = lo_client
      EXCEPTIONS
        OTHERS      = 4 ).

    " 2) fallback: direct URL
    IF sy-subrc <> 0 OR lo_client IS NOT BOUND.
      CLEAR lo_client.
      lv_url = gc_url.
      cl_http_client=>create_by_url(
        EXPORTING
          url    = lv_url
          ssl_id = 'ANONYM'
        IMPORTING
          client = lo_client
        EXCEPTIONS
          OTHERS = 4 ).
      IF sy-subrc <> 0 OR lo_client IS NOT BOUND.
        RETURN.
      ENDIF.
    ENDIF.

    lo_client->request->set_method( 'POST' ).
    lo_client->request->set_header_field( name = 'Content-Type' value = 'application/json' ).
    lo_client->request->set_header_field( name = 'ngrok-skip-browser-warning' value = 'true' ).
    lo_client->request->set_cdata( iv_request ).

    lo_client->send( EXPORTING timeout = 30
                     EXCEPTIONS OTHERS = 4 ).
    IF sy-subrc <> 0.
      lo_client->close( EXCEPTIONS OTHERS = 1 ).
      RETURN.
    ENDIF.

    lo_client->receive( EXCEPTIONS OTHERS = 4 ).
    IF sy-subrc <> 0.
      lo_client->close( EXCEPTIONS OTHERS = 1 ).
      RETURN.
    ENDIF.

    lo_client->response->get_status( IMPORTING code = lv_status ).
    IF lv_status = 200.
      rv_response = lo_client->response->get_cdata( ).
    ENDIF.

    lo_client->close( EXCEPTIONS OTHERS = 1 ).

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->ADD_CHANGE
* +-------------------------------------------------------------------------------------------------+
* | [--->] IV_FIELD                       TYPE        USMD_FIELDNAME
* | [--->] IV_NEW                         TYPE        STRING
* | [--->] IV_CUR                         TYPE        STRING
* | [<-->] CT_CHANGE                      TYPE        TY_T_CHANGE
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD add_change.

    IF iv_new IS INITIAL OR iv_new = iv_cur.
      RETURN.
    ENDIF.
    APPEND VALUE #( fieldname = iv_field value = iv_new ) TO ct_change.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->WRITE_ENTITY
* +-------------------------------------------------------------------------------------------------+
* | [--->] IO_WRITE_DATA                  TYPE REF TO IF_USMD_DELTA_BUFFER_WRITE
* | [--->] IV_ENTITY                      TYPE        USMD_ENTITY
* | [--->] IT_KEY                         TYPE        TY_T_CHANGE
* | [--->] IT_CHANGE                      TYPE        TY_T_CHANGE
* | [--->] IV_KEY_ONLY                    TYPE        ABAP_BOOL (default =ABAP_FALSE)
* | [<-->] CT_MESSAGE                     TYPE        USMD_T_MESSAGE
* | [<-()] RV_OK                          TYPE        ABAP_BOOL
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD write_entity.

    DATA lt_attr TYPE usmd_ts_fieldname.
    DATA lr_row  TYPE REF TO data.
    FIELD-SYMBOLS <lt_write> TYPE ANY TABLE.
    FIELD-SYMBOLS <ls_row>   TYPE any.
    FIELD-SYMBOLS <lv_val>   TYPE any.

    TRY.
        DATA(lr_tab) = io_write_data->create_data_reference(
                         i_entity = iv_entity
                         i_struct = if_usmd_model_ext=>gc_struct_key_attr ).
        IF lr_tab IS NOT BOUND.
          RETURN.
        ENDIF.
        ASSIGN lr_tab->* TO <lt_write>.
        IF sy-subrc <> 0.
          RETURN.
        ENDIF.

        CREATE DATA lr_row LIKE LINE OF <lt_write>.
        ASSIGN lr_row->* TO <ls_row>.

        LOOP AT it_key INTO DATA(ls_key).
          ASSIGN COMPONENT ls_key-fieldname OF STRUCTURE <ls_row> TO <lv_val>.
          IF sy-subrc = 0.
            <lv_val> = ls_key-value.
          ENDIF.
        ENDLOOP.

        LOOP AT it_change INTO DATA(ls_chg).
          ASSIGN COMPONENT ls_chg-fieldname OF STRUCTURE <ls_row> TO <lv_val>.
          IF sy-subrc = 0.
            <lv_val> = ls_chg-value.
            INSERT ls_chg-fieldname INTO TABLE lt_attr.
          ENDIF.
        ENDLOOP.

        " key-only entities (ADDRNO, BP_ADDR) have no attribute to list
        IF lt_attr IS INITIAL AND iv_key_only = abap_false.
          RETURN.
        ENDIF.

        INSERT <ls_row> INTO TABLE <lt_write>.

        io_write_data->write_data(
          EXPORTING
            i_entity     = iv_entity
            it_attribute = lt_attr
            it_data      = <lt_write> ).
        rv_ok = abap_true.

      CATCH cx_usmd_write_error INTO DATA(lx_error).
        APPEND LINES OF lx_error->dt_message TO ct_message.
    ENDTRY.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->WRITE_DERIVED
* +-------------------------------------------------------------------------------------------------+
* | [--->] IO_WRITE_DATA                  TYPE REF TO IF_USMD_DELTA_BUFFER_WRITE
* | [--->] IS_BP                          TYPE        TY_BP_DATA
* | [--->] IS_RESP                        TYPE        TY_BTP_RESPONSE
* | [<---] EV_ADDR_STATE                  TYPE        STRING
* | [<---] EV_TAX_WRITTEN                 TYPE        ABAP_BOOL
* | [<-->] CT_MESSAGE                     TYPE        USMD_T_MESSAGE
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD write_derived.

    DATA lt_key TYPE ty_t_change.
    DATA lt_chg TYPE ty_t_change.
    DATA lv_name_written TYPE abap_bool.
    DATA lv_addrno TYPE string.
    DATA lv_ok TYPE abap_bool.
    DATA lv_tax_type TYPE string.
    DATA lv_tax_num  TYPE string.
    DATA lv_tax_field TYPE usmd_fieldname.

    CLEAR ev_tax_written.
    " an address row is already on screen: nothing to verify against, unless a write fails below
    ev_addr_state = COND #( WHEN is_bp-has_postal = abap_true THEN gc_addr_ok ).

    IF is_bp-bp_header IS INITIAL.
      RETURN.
    ENDIF.

    " BP_CENTRL: standardized name and search terms
    add_change( EXPORTING iv_field  = 'NAME_ORG1'
                          iv_new    = is_resp-derived_name_org1
                          iv_cur    = is_bp-name_org1
                CHANGING  ct_change = lt_chg ).
    add_change( EXPORTING iv_field  = 'BU_SORT1'
                          iv_new    = is_resp-derived_bu_sort1
                          iv_cur    = is_bp-bu_sort1
                CHANGING  ct_change = lt_chg ).
    add_change( EXPORTING iv_field  = 'BU_SORT2'
                          iv_new    = is_resp-derived_bu_sort2
                          iv_cur    = is_bp-bu_sort2
                CHANGING  ct_change = lt_chg ).

    " NAME_ORG1 is part of this write -> keep AD_NAME_O-NAME1 in sync below
    READ TABLE lt_chg TRANSPORTING NO FIELDS WITH KEY fieldname = 'NAME_ORG1'.
    IF sy-subrc = 0.
      lv_name_written = abap_true.
    ENDIF.

    IF lt_chg IS NOT INITIAL.
      lt_key = VALUE #( ( fieldname = 'BP_HEADER' value = is_bp-bp_header ) ).
      write_entity( EXPORTING io_write_data = io_write_data
                              iv_entity     = gc_entity_centrl
                              it_key        = lt_key
                              it_change     = lt_chg
                    CHANGING  ct_message    = ct_message ).
    ENDIF.

    " BP_TAXNUM: tax category + VAT number. Written when the user has not maintained a tax number
    " yet, or when the service returns a number that differs from the one on the screen.
    " Independent of the address, so it is done before the ADDRNO check below.
    get_derived_tax( EXPORTING is_resp = is_resp
                     IMPORTING ev_type = lv_tax_type
                               ev_num  = lv_tax_num ).
    IF lv_tax_type IS NOT INITIAL AND lv_tax_num IS NOT INITIAL
       AND lv_tax_num <> is_bp-taxnum
       " the long tax number field already holds exactly this number
       AND NOT ( is_bp-taxnum IS INITIAL AND is_bp-taxnumxl = lv_tax_num ).
      " TAXNUM holds 20 characters, longer numbers go to TAXNUMXL
      lv_tax_field = COND #( WHEN strlen( lv_tax_num ) <= gc_taxnum_length
                             THEN 'TAXNUM' ELSE 'TAXNUMXL' ).
      lt_key = VALUE #( ( fieldname = 'BP_HEADER' value = is_bp-bp_header )
                        ( fieldname = 'BP_TX_TYP' value = lv_tax_type ) ).
      lt_chg = VALUE #( ( fieldname = lv_tax_field value = lv_tax_num ) ).
      ev_tax_written = write_entity( EXPORTING io_write_data = io_write_data
                                               iv_entity     = gc_entity_taxnum
                                               it_key        = lt_key
                                               it_change     = lt_chg
                                     CHANGING  ct_message    = ct_message ).
    ENDIF.

    " AD_POSTAL: collect what the service derived
    CLEAR lt_chg.
    add_change( EXPORTING iv_field  = 'STREET'
                          iv_new    = is_resp-derived_street
                          iv_cur    = is_bp-street
                CHANGING  ct_change = lt_chg ).
    add_change( EXPORTING iv_field  = 'HOUSE_NR1'
                          iv_new    = is_resp-derived_house_num
                          iv_cur    = is_bp-house_nr1
                CHANGING  ct_change = lt_chg ).
    add_change( EXPORTING iv_field  = 'STRSUPPL1'
                          iv_new    = is_resp-derived_str_suppl1
                          iv_cur    = is_bp-strsuppl1
                CHANGING  ct_change = lt_chg ).
    add_change( EXPORTING iv_field  = 'POST_COD1'
                          iv_new    = is_resp-derived_postal_code
                          iv_cur    = is_bp-post_cod1
                CHANGING  ct_change = lt_chg ).
    add_change( EXPORTING iv_field  = 'CITY1'
                          iv_new    = is_resp-derived_city
                          iv_cur    = is_bp-city1
                CHANGING  ct_change = lt_chg ).
    add_change( EXPORTING iv_field  = 'REF_POSTA'
                          iv_new    = is_resp-derived_country
                          iv_cur    = is_bp-ref_posta
                CHANGING  ct_change = lt_chg ).
    add_change( EXPORTING iv_field  = 'RFE_POST'
                          iv_new    = is_resp-derived_region
                          iv_cur    = is_bp-rfe_post
                CHANGING  ct_change = lt_chg ).

    lv_addrno = is_bp-addrno.

    IF lv_addrno IS INITIAL.
      " No ADDRNO is in process in this change request (Address UIBB completely blank).
      " A derivation may only write rows whose entity keys are already in process in the CR
      " (CL_USMD_DATA_CHECK=>CHECK_ALLOWED_CHANGES, messages USMD1A 060/061) and the model API offers
      " no way to add a key, so creating the address here would only raise
      " "Addr. No. currently not in process". Do not try; tell the user what to do instead.
      IF lt_chg IS NOT INITIAL.
        ev_addr_state = gc_addr_missing.
      ENDIF.
      RETURN.
    ELSEIF is_bp-has_postal = abap_false AND is_bp-has_hook = abap_false AND lt_chg IS NOT INITIAL.
      " ADDRNO is known (entity ADDRNO) but not yet linked to the BP: add the hook row
      lt_key = VALUE #( ( fieldname = 'BP_HEADER' value = is_bp-bp_header )
                        ( fieldname = 'ADDRNO'    value = lv_addrno ) ).
      lv_ok = write_entity( EXPORTING io_write_data = io_write_data
                                      iv_entity     = gc_entity_addr
                                      it_key        = lt_key
                                      it_change     = VALUE ty_t_change( )
                                      iv_key_only   = abap_true
                            CHANGING  ct_message    = ct_message ).
      IF lv_ok = abap_false.
        ev_addr_state = gc_addr_failed.
        RETURN.
      ENDIF.
    ENDIF.

    IF lt_chg IS NOT INITIAL.
      lt_key = VALUE #( ( fieldname = 'BP_HEADER' value = is_bp-bp_header )
                        ( fieldname = 'ADDRNO'    value = lv_addrno )
                        ( fieldname = 'AD_NATION' value = is_bp-ad_nation ) ).
      lv_ok = write_entity( EXPORTING io_write_data = io_write_data
                                      iv_entity     = gc_entity_postal
                                      it_key        = lt_key
                                      it_change     = lt_chg
                            CHANGING  ct_message    = ct_message ).
      ev_addr_state = COND #( WHEN lv_ok = abap_true THEN gc_addr_ok ELSE gc_addr_failed ).
    ENDIF.

    " AD_NAME_O: NAME1 follows the derived organisation name (same ADDRNO / AD_NATION)
    IF lv_name_written = abap_true.
      DATA(lv_name) = COND string( WHEN is_resp-derived_name_org1 IS NOT INITIAL
                                   THEN is_resp-derived_name_org1
                                   ELSE is_bp-name_org1 ).
      CLEAR lt_chg.
      add_change( EXPORTING iv_field  = 'NAME1'
                            iv_new    = lv_name
                            iv_cur    = is_bp-name1
                  CHANGING  ct_change = lt_chg ).
      IF lt_chg IS NOT INITIAL.
        lt_key = VALUE #( ( fieldname = 'BP_HEADER' value = is_bp-bp_header )
                          ( fieldname = 'ADDRNO'    value = lv_addrno )
                          ( fieldname = 'AD_NATION' value = is_bp-ad_nation ) ).
        write_entity( EXPORTING io_write_data = io_write_data
                                iv_entity     = gc_entity_name_o
                                it_key        = lt_key
                                it_change     = lt_chg
                      CHANGING  ct_message    = ct_message ).
      ENDIF.
    ENDIF.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->GET_TEMPLATE
* +-------------------------------------------------------------------------------------------------+
* | [--->] IV_MSGNO                       TYPE        SYMSGNO
* | [<-()] RV_TEXT                        TYPE        STRING
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD get_template.

    " Texts mirror message class ZMDG_BP_AI_VAL 001-007 (class could not be populated, see report)
    CASE iv_msgno.
      WHEN '001'.
        rv_text = 'EU VAT &1 verified (&2): &3'.
      WHEN '002'.
        rv_text = 'EU VAT &1 is INVALID in official VIES registry (&2)'.
      WHEN '003'.
        rv_text = 'Tax Country (&1) does not match Address Country (&2)'.
      WHEN '004'.
        rv_text = 'Address verified & enriched: Postal &1, City &2, Region &3 (&4)'.
      WHEN '005'.
        rv_text = 'Address mismatch: Entered &1, Official registry is &2 (&3)'.
      WHEN '006'.
        rv_text = 'AI Duplicate Alert: &1% match with existing BP &2 (&3)'.
      WHEN '007'.
        rv_text = 'AI Standardized Name: &1 | Search Terms: &2 / &3'.
      WHEN '008'.
        rv_text = 'Address could not be written to the screen, please maintain it manually: Postal &1, City &2'.
      WHEN '009'.
        rv_text = 'No address on the screen yet: enter Country in the Address tab and click Check again to get street, postal code, city and region'.
    ENDCASE.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->ADD_MESSAGE
* +-------------------------------------------------------------------------------------------------+
* | [--->] IV_MSGTY                       TYPE        SYMSGTY
* | [--->] IV_MSGNO                       TYPE        SYMSGNO
* | [--->] IV_V1                          TYPE        STRING(optional)
* | [--->] IV_V2                          TYPE        STRING(optional)
* | [--->] IV_V3                          TYPE        STRING(optional)
* | [--->] IV_V4                          TYPE        STRING(optional)
* | [<-->] CT_MESSAGE                     TYPE        USMD_T_MESSAGE
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD add_message.

    DATA ls_msg   TYPE usmd_s_message.
    DATA lv_text  TYPE string.
    DATA lv_len   TYPE i.
    DATA lv_off   TYPE i.
    DATA lv_n     TYPE i.
    DATA lv_chunk TYPE symsgv.

    lv_text = get_template( iv_msgno ).
    REPLACE ALL OCCURRENCES OF '&1' IN lv_text WITH iv_v1.
    REPLACE ALL OCCURRENCES OF '&2' IN lv_text WITH iv_v2.
    REPLACE ALL OCCURRENCES OF '&3' IN lv_text WITH iv_v3.
    REPLACE ALL OCCURRENCES OF '&4' IN lv_text WITH iv_v4.

    " Carrier message 00/001 = '&1&2&3&4...': text is split over MSGV1..4 (50 chars each)
    lv_len = strlen( lv_text ).
    IF lv_len > 200.
      lv_len = 200.
    ENDIF.

    ls_msg-msgid = gc_msgid.
    ls_msg-msgty = iv_msgty.
    ls_msg-msgno = gc_msgno.

    DO 4 TIMES.
      IF lv_off >= lv_len.
        EXIT.
      ENDIF.
      lv_n = nmin( val1 = 50 val2 = lv_len - lv_off ).
      " do not end a chunk on a blank (trailing blanks of a message variable are lost)
      WHILE lv_n > 1 AND substring( val = lv_text off = lv_off + lv_n - 1 len = 1 ) = ` `.
        lv_n = lv_n - 1.
      ENDWHILE.
      lv_chunk = substring( val = lv_text off = lv_off len = lv_n ).
      CASE sy-index.
        WHEN 1.
          ls_msg-msgv1 = lv_chunk.
        WHEN 2.
          ls_msg-msgv2 = lv_chunk.
        WHEN 3.
          ls_msg-msgv3 = lv_chunk.
        WHEN 4.
          ls_msg-msgv4 = lv_chunk.
      ENDCASE.
      lv_off = lv_off + lv_n.
    ENDDO.

    APPEND ls_msg TO ct_message.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->ADD_MESSAGES
* +-------------------------------------------------------------------------------------------------+
* | [--->] IS_BP                          TYPE        TY_BP_DATA
* | [--->] IS_RESP                        TYPE        TY_BTP_RESPONSE
* | [--->] IV_ADDR_STATE                  TYPE        STRING(optional)
* | [<-->] CT_MESSAGE                     TYPE        USMD_T_MESSAGE
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD add_messages.

    " --- VAT ---
    DATA(lv_vat) = COND string( WHEN is_resp-vat_number IS NOT INITIAL
                                THEN is_resp-vat_number
                                WHEN is_resp-derived_tax_num IS NOT INITIAL
                                THEN is_resp-derived_tax_num
                                ELSE is_bp-taxnum ).
    CASE is_resp-vat_status.
      WHEN 'VALID'.
        add_message( EXPORTING iv_msgty = 'I' iv_msgno = '001'
                               iv_v1 = lv_vat
                               iv_v2 = is_resp-vat_country
                               iv_v3 = is_resp-vat_official_name
                     CHANGING  ct_message = ct_message ).
      WHEN 'INVALID'.
        add_message( EXPORTING iv_msgty = 'W' iv_msgno = '002'
                               iv_v1 = lv_vat
                               iv_v2 = is_resp-vat_country
                     CHANGING  ct_message = ct_message ).
      WHEN 'COUNTRY_MISMATCH'.
        add_message( EXPORTING iv_msgty = 'W' iv_msgno = '003'
                               iv_v1 = is_resp-vat_country
                               iv_v2 = is_bp-ref_posta
                     CHANGING  ct_message = ct_message ).
    ENDCASE.

    " --- Address ---
    DATA(lv_post) = COND string( WHEN is_resp-derived_postal_code IS NOT INITIAL
                                 THEN is_resp-derived_postal_code
                                 ELSE is_bp-post_cod1 ).
    DATA(lv_city) = COND string( WHEN is_resp-derived_city IS NOT INITIAL
                                 THEN is_resp-derived_city
                                 ELSE is_bp-city1 ).
    DATA(lv_reg)  = COND string( WHEN is_resp-derived_region IS NOT INITIAL
                                 THEN is_resp-derived_region
                                 ELSE is_bp-rfe_post ).
    CASE is_resp-addr_status.
      WHEN 'VERIFIED' OR 'ENRICHED'.
        " Issue 1: only claim "verified & enriched" when the address really is on the screen
        IF iv_addr_state = gc_addr_ok.
          add_message( EXPORTING iv_msgty = 'I' iv_msgno = '004'
                                 iv_v1 = lv_post
                                 iv_v2 = lv_city
                                 iv_v3 = lv_reg
                                 iv_v4 = is_resp-addr_status
                       CHANGING  ct_message = ct_message ).
        ELSEIF iv_addr_state = gc_addr_failed.
          add_message( EXPORTING iv_msgty = 'W' iv_msgno = '008'
                                 iv_v1 = lv_post
                                 iv_v2 = lv_city
                       CHANGING  ct_message = ct_message ).
        ENDIF.
      WHEN 'MISMATCH'.
        add_message( EXPORTING iv_msgty = 'W' iv_msgno = '005'
                               iv_v1 = |{ is_bp-post_cod1 } { is_bp-city1 }|
                               iv_v2 = |{ lv_post } { lv_city }|
                               iv_v3 = is_resp-addr_status
                     CHANGING  ct_message = ct_message ).
    ENDCASE.

    " derived address data exists but there is no address on the screen to put it into
    IF iv_addr_state = gc_addr_missing.
      add_message( EXPORTING iv_msgty = 'W' iv_msgno = '009'
                   CHANGING  ct_message = ct_message ).
    ENDIF.

    " --- Duplicate ---
    IF is_resp-dup_status = 'DUPLICATE_FOUND'.
      add_message( EXPORTING iv_msgty = 'W' iv_msgno = '006'
                             iv_v1 = is_resp-dup_score
                             iv_v2 = is_resp-dup_bp_id
                             iv_v3 = is_resp-dup_bp_name
                   CHANGING  ct_message = ct_message ).
    ENDIF.

    " --- AI standardization ---
    IF is_resp-derived_name_org1 IS NOT INITIAL
       OR is_resp-derived_bu_sort1 IS NOT INITIAL
       OR is_resp-derived_bu_sort2 IS NOT INITIAL.
      add_message( EXPORTING iv_msgty = 'I' iv_msgno = '007'
                             iv_v1 = is_resp-derived_name_org1
                             iv_v2 = is_resp-derived_bu_sort1
                             iv_v3 = is_resp-derived_bu_sort2
                   CHANGING  ct_message = ct_message ).
    ENDIF.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->READ_ADDRESS_NUMBER
* +-------------------------------------------------------------------------------------------------+
* | [--->] IO_MODEL                       TYPE REF TO IF_USMD_MODEL_EXT
* | [--->] IO_CHANGED_DATA                TYPE REF TO IF_USMD_DELTA_BUFFER_READ
* | [--->] IV_BP                          TYPE        STRING
* | [<---] EV_ADDRNO                      TYPE        STRING
* | [<---] EV_HOOKED                      TYPE        ABAP_BOOL
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD read_address_number.

    DATA lr_data TYPE REF TO data.
    FIELD-SYMBOLS <lt_data> TYPE ANY TABLE.
    FIELD-SYMBOLS <ls_row>  TYPE any.

    CLEAR: ev_addrno, ev_hooked.

    " 1) hook entity BP_ADDR (BP_HEADER + ADDRNO): the address is already linked to this BP
    lr_data = read_entity( io_model        = io_model
                           io_changed_data = io_changed_data
                           iv_entity       = gc_entity_addr
                           iv_bp           = iv_bp ).
    IF lr_data IS BOUND.
      ASSIGN lr_data->* TO <lt_data>.
      LOOP AT <lt_data> ASSIGNING <ls_row>.
        ev_addrno = get_value( is_row = <ls_row> iv_name = 'ADDRNO' ).
        IF ev_addrno IS NOT INITIAL.
          ev_hooked = abap_true.
          RETURN.
        ENDIF.
      ENDLOOP.
    ENDIF.

    " 2) entity ADDRNO of this roundtrip (key-only, no BP_HEADER: changed data only)
    CLEAR lr_data.
    lr_data = read_entity( io_model        = io_model
                           io_changed_data = io_changed_data
                           iv_entity       = gc_entity_addrno ).
    IF lr_data IS BOUND.
      ASSIGN lr_data->* TO <lt_data>.
      LOOP AT <lt_data> ASSIGNING <ls_row>.
        ev_addrno = get_value( is_row = <ls_row> iv_name = 'ADDRNO' ).
        IF ev_addrno IS NOT INITIAL.
          RETURN.
        ENDIF.
      ENDLOOP.
    ENDIF.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->BUILD_ACRONYM_PATTERN
* +-------------------------------------------------------------------------------------------------+
* | [--->] IV_WORD                        TYPE        STRING
* | [<-()] RV_PATTERN                     TYPE        STRING
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD build_acronym_pattern.

    " IBM -> 'I* B* M*' (CP pattern for the match code of 'International Business Machines');
    " only 2 to 5 letters qualify as an acronym
    IF NOT matches( val = iv_word pcre = `\p{L}{2,5}` ).
      RETURN.
    ENDIF.

    DO strlen( iv_word ) TIMES.
      DATA(lv_ch) = substring( val = iv_word off = sy-index - 1 len = 1 ).
      rv_pattern = COND #( WHEN rv_pattern IS INITIAL
                           THEN |{ lv_ch }*|
                           ELSE |{ rv_pattern } { lv_ch }*| ).
    ENDDO.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->MERGE_CANDIDATES
* +-------------------------------------------------------------------------------------------------+
* | [--->] IT_ROWS                        TYPE        TY_T_BP_ROW
* | [<-->] CT_BPS                         TYPE        TY_T_EXISTING_BP
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD merge_candidates.

    " append rows that are not yet in the result, up to gc_max_candidates
    LOOP AT it_rows INTO DATA(ls_row).
      IF lines( ct_bps ) >= gc_max_candidates.
        RETURN.
      ENDIF.
      READ TABLE ct_bps TRANSPORTING NO FIELDS WITH KEY bp_id = ls_row-partner.
      IF sy-subrc = 0.
        CONTINUE.
      ENDIF.
      APPEND VALUE #( bp_id = ls_row-partner
                      name  = ls_row-name_org1
                      sort1 = ls_row-bu_sort1
                      sort2 = ls_row-bu_sort2 ) TO ct_bps.
    ENDLOOP.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->READ_EXISTING_BPS_FROM_BUT000
* +-------------------------------------------------------------------------------------------------+
* | [--->] IV_NAME                        TYPE        STRING
* | [--->] IV_SORT1                       TYPE        STRING(optional)
* | [--->] IV_SELF                        TYPE        STRING(optional)
* | [<-()] RT_BPS                         TYPE        TY_T_EXISTING_BP
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD read_existing_bps_from_but000.

    " Duplicate candidates from the real organisation partners (BUT000-TYPE = '2'), at most 25:
    "  1) keyword hits: match code / search terms start with a keyword of the entered name or
    "     search term 1 (the first keyword may also sit anywhere in the match code)
    "  2) acronym hits: a first word of 2-5 letters (IBM, BMW, BASF, KPMG) is matched against the
    "     initials of longer names ('I* B* M*' finds INTERNATIONAL BUSINESS MACHINES)
    "  3) fill-up with the most recently changed / created organisations
    CONSTANTS lc_max_keywords TYPE i VALUE 3.

    DATA lt_rows  TYPE ty_t_bp_row.
    DATA lt_words TYPE string_table.
    DATA lt_used  TYPE string_table.
    DATA lr_name  TYPE RANGE OF but000-mc_name1.
    DATA lr_sort  TYPE RANGE OF but000-bu_sort1.
    DATA lr_acro  TYPE RANGE OF but000-mc_name1.
    DATA lv_text  TYPE string.
    DATA lv_word  TYPE string.
    DATA lv_acro  TYPE string.
    DATA lv_self  TYPE but000-partner.

    IF iv_self IS NOT INITIAL.
      lv_self = |{ iv_self ALPHA = IN }|.
    ENDIF.

    lv_text = to_upper( condense( |{ iv_name } { iv_sort1 }| ) ).
    SPLIT lv_text AT ` ` INTO TABLE lt_words.
    LOOP AT lt_words INTO lv_word.
      DATA(lv_tabix) = sy-tabix.
      " keep letters and digits only: the value ends up in a CP pattern
      lv_word = replace( val = lv_word pcre = `[^\p{L}\p{N}]` with = `` occ = 0 ).

      " the very first word may be an acronym
      IF lv_tabix = 1.
        lv_acro = build_acronym_pattern( lv_word ).
        IF lv_acro IS NOT INITIAL.
          APPEND VALUE #( sign = 'I' option = 'CP' low = lv_acro ) TO lr_acro.
        ENDIF.
      ENDIF.

      IF strlen( lv_word ) < 3.
        CONTINUE.
      ENDIF.
      READ TABLE lt_used TRANSPORTING NO FIELDS WITH KEY table_line = lv_word.
      IF sy-subrc = 0.
        CONTINUE.
      ENDIF.
      " first keyword: anywhere in the match code (*IBM*), the others: start of match code
      APPEND VALUE #( sign = 'I' option = 'CP'
                      low = COND #( WHEN lt_used IS INITIAL THEN |*{ lv_word }*| ELSE |{ lv_word }*| ) )
             TO lr_name.
      APPEND VALUE #( sign = 'I' option = 'CP' low = |{ lv_word }*| ) TO lr_sort.
      APPEND lv_word TO lt_used.
      IF lines( lt_used ) >= lc_max_keywords.
        EXIT.
      ENDIF.
    ENDLOOP.

    TRY.
        " 1) keyword hits
        IF lr_name IS NOT INITIAL.
          SELECT partner, name_org1, bu_sort1, bu_sort2, chdat, crdat
            FROM but000
            WHERE type = '2'
              AND xdele = @abap_false
              AND partner <> @lv_self
              AND ( mc_name1 IN @lr_name
                 OR bu_sort1 IN @lr_sort
                 OR bu_sort2 IN @lr_sort )
            ORDER BY partner DESCENDING
            INTO TABLE @lt_rows
            UP TO @gc_max_candidates ROWS.
          merge_candidates( EXPORTING it_rows = lt_rows CHANGING ct_bps = rt_bps ).
        ENDIF.

        " 2) acronym hits
        IF lr_acro IS NOT INITIAL AND lines( rt_bps ) < gc_max_candidates.
          CLEAR lt_rows.
          SELECT partner, name_org1, bu_sort1, bu_sort2, chdat, crdat
            FROM but000
            WHERE type = '2'
              AND xdele = @abap_false
              AND partner <> @lv_self
              AND mc_name1 IN @lr_acro
            ORDER BY partner DESCENDING
            INTO TABLE @lt_rows
            UP TO @gc_max_candidates ROWS.
          merge_candidates( EXPORTING it_rows = lt_rows CHANGING ct_bps = rt_bps ).
        ENDIF.

        " 3) fill the remaining slots with the most recently changed / created organisations
        IF lines( rt_bps ) < gc_max_candidates.
          CLEAR lt_rows.
          SELECT partner, name_org1, bu_sort1, bu_sort2, chdat, crdat
            FROM but000
            WHERE type = '2'
              AND xdele = @abap_false
              AND partner <> @lv_self
              AND name_org1 <> @space
            ORDER BY chdat DESCENDING, crdat DESCENDING
            INTO TABLE @lt_rows
            UP TO @gc_max_candidates ROWS.
          merge_candidates( EXPORTING it_rows = lt_rows CHANGING ct_bps = rt_bps ).
        ENDIF.
      CATCH cx_sy_open_sql_error.
        " the duplicate check must never block the validation itself; keep what was found so far
        RETURN.
    ENDTRY.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->GET_REQUEST_HASH
* +-------------------------------------------------------------------------------------------------+
* | [--->] IS_REQUEST                     TYPE        TY_BTP_REQUEST
* | [<-()] RV_HASH                        TYPE        STRING
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD get_request_hash.

    " hash of the request WITHOUT the BUT000 candidates (they do not describe the BP on screen)
    DATA(ls_req) = is_request.
    CLEAR ls_req-existing_bps.
    DATA(lv_json) = /ui2/cl_json=>serialize( data        = ls_req
                                             pretty_name = /ui2/cl_json=>pretty_mode-low_case ).
    TRY.
        cl_abap_message_digest=>calculate_hash_for_char(
          EXPORTING
            if_algorithm  = 'SHA1'
            if_data       = lv_json
          IMPORTING
            ef_hashstring = rv_hash ).
      CATCH cx_abap_message_digest.
        " no hash -> no caching, the service is simply called
        CLEAR rv_hash.
    ENDTRY.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->GET_DERIVED_TAX
* +-------------------------------------------------------------------------------------------------+
* | [--->] IS_RESP                        TYPE        TY_BTP_RESPONSE
* | [<---] EV_TYPE                        TYPE        STRING
* | [<---] EV_NUM                         TYPE        STRING
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD get_derived_tax.

    CLEAR: ev_type, ev_num.

    ev_num  = condense( is_resp-derived_tax_num ).
    ev_type = condense( is_resp-derived_tax_type ).

    " no own tax number from the service: use the number VIES validated
    IF ev_num IS INITIAL AND is_resp-vat_status = 'VALID' AND is_resp-vat_number IS NOT INITIAL.
      ev_num = condense( is_resp-vat_number ).
    ENDIF.

    IF ev_num IS INITIAL.
      CLEAR ev_type.
      RETURN.
    ENDIF.

    " tax category defaults to <country>0, e.g. DE0 (BP tax category of the EU VAT ID)
    IF ev_type IS INITIAL AND is_resp-vat_country IS NOT INITIAL.
      ev_type = condense( is_resp-vat_country ) && '0'.
    ENDIF.

    TRANSLATE ev_num  TO UPPER CASE.
    TRANSLATE ev_type TO UPPER CASE.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->KEEP_DERIVED
* +-------------------------------------------------------------------------------------------------+
* | [--->] IV_NEW                         TYPE        STRING
* | [<-->] CV_CUR                         TYPE        STRING
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD keep_derived.

    IF iv_new IS NOT INITIAL.
      cv_cur = iv_new.
    ENDIF.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->BUILD_POST_STATE
* +-------------------------------------------------------------------------------------------------+
* | [--->] IS_BP                          TYPE        TY_BP_DATA
* | [--->] IS_RESP                        TYPE        TY_BTP_RESPONSE
* | [--->] IV_ADDRESS                     TYPE        ABAP_BOOL (default =ABAP_TRUE)
* | [--->] IV_TAX                         TYPE        ABAP_BOOL (default =ABAP_FALSE)
* | [<-()] RS_BP                          TYPE        TY_BP_DATA
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD build_post_state.

    " what the screen holds once write_derived has done its work
    rs_bp = is_bp.
    keep_derived( EXPORTING iv_new = is_resp-derived_name_org1 CHANGING cv_cur = rs_bp-name_org1 ).
    keep_derived( EXPORTING iv_new = is_resp-derived_name_org1 CHANGING cv_cur = rs_bp-name1 ).
    keep_derived( EXPORTING iv_new = is_resp-derived_bu_sort1 CHANGING cv_cur = rs_bp-bu_sort1 ).
    keep_derived( EXPORTING iv_new = is_resp-derived_bu_sort2 CHANGING cv_cur = rs_bp-bu_sort2 ).
    " BP_TAXNUM was written: Pass 2 reads this tax category and number back from the screen
    IF iv_tax = abap_true.
      get_derived_tax( EXPORTING is_resp = is_resp
                       IMPORTING ev_type = rs_bp-tax_type
                                 ev_num  = DATA(lv_tax_num) ).
      IF strlen( lv_tax_num ) <= gc_taxnum_length.
        rs_bp-taxnum = lv_tax_num.
      ELSE.
        rs_bp-taxnumxl = lv_tax_num.
      ENDIF.
    ENDIF.
    IF iv_address = abap_false.
      RETURN.
    ENDIF.
    keep_derived( EXPORTING iv_new = is_resp-derived_street CHANGING cv_cur = rs_bp-street ).
    keep_derived( EXPORTING iv_new = is_resp-derived_house_num CHANGING cv_cur = rs_bp-house_nr1 ).
    keep_derived( EXPORTING iv_new = is_resp-derived_str_suppl1 CHANGING cv_cur = rs_bp-strsuppl1 ).
    keep_derived( EXPORTING iv_new = is_resp-derived_postal_code CHANGING cv_cur = rs_bp-post_cod1 ).
    keep_derived( EXPORTING iv_new = is_resp-derived_city CHANGING cv_cur = rs_bp-city1 ).
    keep_derived( EXPORTING iv_new = is_resp-derived_country CHANGING cv_cur = rs_bp-ref_posta ).
    keep_derived( EXPORTING iv_new = is_resp-derived_region CHANGING cv_cur = rs_bp-rfe_post ).

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->CACHE_LOAD
* +-------------------------------------------------------------------------------------------------+
* | [<-()] RT_CACHE                       TYPE        TY_T_CACHE
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD cache_load.

    " ABAP memory of the user session; entries older than mv_cache_ttl seconds are dropped
    DATA lt_cache TYPE ty_t_cache.
    DATA lv_age   TYPE i.

    IMPORT cache = lt_cache FROM MEMORY ID gc_mem_id.
    IF sy-subrc <> 0.
      CLEAR lt_cache.
    ENDIF.

    LOOP AT lt_cache INTO DATA(ls_cache).
      lv_age = ( sy-datum - ls_cache-datum ) * 86400 + ( sy-uzeit - ls_cache-uzeit ).
      IF lv_age < 0 OR lv_age >= mv_cache_ttl.
        CONTINUE.
      ENDIF.
      APPEND ls_cache TO rt_cache.
    ENDLOOP.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->CACHE_LOOKUP
* +-------------------------------------------------------------------------------------------------+
* | [--->] IV_HASH                        TYPE        STRING
* | [<---] EV_KIND                        TYPE        CHAR1
* | [<---] EV_RESPONSE                    TYPE        STRING
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD cache_lookup.

    CLEAR: ev_kind, ev_response.
    DATA(lt_cache) = cache_load( ).
    READ TABLE lt_cache INTO DATA(ls_cache) WITH KEY hash = iv_hash.
    IF sy-subrc = 0.
      ev_kind     = ls_cache-kind.
      ev_response = ls_cache-response.
    ENDIF.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->CACHE_STORE
* +-------------------------------------------------------------------------------------------------+
* | [--->] IV_HASH                        TYPE        STRING
* | [--->] IV_KIND                        TYPE        CHAR1
* | [--->] IV_RESPONSE                    TYPE        STRING(optional)
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD cache_store.

    DATA(lt_cache) = cache_load( ).
    DELETE lt_cache WHERE hash = iv_hash.
    APPEND VALUE #( hash     = iv_hash
                    kind     = iv_kind
                    response = iv_response
                    datum    = sy-datum
                    uzeit    = sy-uzeit ) TO lt_cache.
    EXPORT cache = lt_cache TO MEMORY ID gc_mem_id.

  ENDMETHOD.


* <SIGNATURE>---------------------------------------------------------------------------------------+
* | Instance Private Method ZCL_MDG_BP_BTP_AI_GUARDIAN->CLEAR_CACHE
* +-------------------------------------------------------------------------------------------------+
* +--------------------------------------------------------------------------------------</SIGNATURE>
  METHOD clear_cache.

    FREE MEMORY ID gc_mem_id.

  ENDMETHOD.
ENDCLASS.
