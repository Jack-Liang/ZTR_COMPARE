"--------------------------------------------------------------------
" TR Compare: shared serializer (used by local tool AND remote RFC FM)
"
" Serializes a list of TADIR objects (e.g. the object list of a
" transport request) using the abapGit object engine. The file path
" is derived deterministically from the object itself so that both
" systems produce identical paths regardless of package structure.
"
" Requires: abapGit developer version (global classes), 702 SP8+
"--------------------------------------------------------------------
CLASS zcl_abapgit_tr_serializer DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.

    TYPES:
      BEGIN OF ty_error,
        obj_type TYPE tadir-object,
        obj_name TYPE tadir-obj_name,
        message  TYPE string,
      END OF ty_error,
      ty_errors TYPE STANDARD TABLE OF ty_error WITH DEFAULT KEY.

    METHODS serialize
      IMPORTING
        it_tadir          TYPE zif_abapgit_definitions=>ty_tadir_tt
        iv_main_lang_only TYPE abap_bool DEFAULT abap_true
      RETURNING
        VALUE(rt_files)   TYPE zif_abapgit_definitions=>ty_files_item_tt
      RAISING
        zcx_abapgit_exception.

    METHODS get_errors
      RETURNING
        VALUE(rt_errors) TYPE ty_errors.

  PRIVATE SECTION.

    DATA mt_errors TYPE ty_errors.

    METHODS build_path
      IMPORTING
        is_tadir       TYPE zif_abapgit_definitions=>ty_tadir
      RETURNING
        VALUE(rv_path) TYPE string.

ENDCLASS.



CLASS zcl_abapgit_tr_serializer IMPLEMENTATION.


  METHOD serialize.

    DATA:
      ls_tadir     LIKE LINE OF it_tadir,
      ls_tadir_db  TYPE zif_abapgit_definitions=>ty_tadir,
      ls_item      TYPE zif_abapgit_definitions=>ty_item,
      lv_lang      TYPE spras,
      li_i18n      TYPE REF TO zcl_abapgit_i18n_params,
      ls_ser       TYPE zif_abapgit_objects=>ty_serialization,
      ls_file_item LIKE LINE OF rt_files,
      lx_error     TYPE REF TO cx_root,
      lv_msg       TYPE string,
      ls_file      LIKE LINE OF ls_ser-files,
      ls_err       LIKE LINE OF mt_errors.

    LOOP AT it_tadir INTO ls_tadir WHERE pgmid = 'R3TR'.

      " Master language might be initial if the list came in via RFC
      " without TADIR details
      IF ls_tadir-masterlang IS INITIAL.
        ls_tadir_db = zcl_abapgit_factory=>get_tadir( )->read_single(
          iv_object   = ls_tadir-object
          iv_obj_name = ls_tadir-obj_name ).
        IF ls_tadir_db-masterlang IS NOT INITIAL.
          ls_tadir-masterlang = ls_tadir_db-masterlang.
        ENDIF.
      ENDIF.

      CLEAR ls_item.
      ls_item-obj_type             = ls_tadir-object.
      ls_item-obj_name             = ls_tadir-obj_name.
      ls_item-srcsystem            = ls_tadir-srcsystem.
      ls_item-origlang             = ls_tadir-masterlang.
      ls_item-abap_language_version = '*'.

      lv_lang = ls_tadir-masterlang.
      IF lv_lang IS INITIAL.
        lv_lang = zif_abapgit_definitions=>c_english.
      ENDIF.

      TRY.
          li_i18n = zcl_abapgit_i18n_params=>new(
            iv_main_language      = lv_lang
            iv_main_language_only = iv_main_lang_only ).

          ls_ser = zcl_abapgit_objects=>serialize(
            is_item        = ls_item
            io_i18n_params = li_i18n ).

          LOOP AT ls_ser-files INTO ls_file.
            CLEAR ls_file_item.
            ls_file_item-file      = ls_file.
            ls_file_item-file-path = build_path( ls_tadir ).
            ls_file_item-item      = ls_item.
            APPEND ls_file_item TO rt_files.
          ENDLOOP.

        CATCH cx_root INTO lx_error.
          lv_msg = lx_error->get_text( ).
          IF lv_msg IS INITIAL.
            lv_msg = cl_abap_typedescr=>describe_by_object_ref( lx_error )->absolute_name.
          ENDIF.
          CLEAR ls_err.
          ls_err-obj_type = ls_tadir-object.
          ls_err-obj_name = ls_tadir-obj_name.
          ls_err-message  = lv_msg.
          APPEND ls_err TO mt_errors.
      ENDTRY.

    ENDLOOP.

  ENDMETHOD.


  METHOD get_errors.
    rt_errors = mt_errors.
  ENDMETHOD.


  METHOD build_path.

    " Path must be identical on both systems. Do NOT use the abapGit
    " folder logic (package based) - packages may differ between
    " the compared systems.
    rv_path = |/src/{ is_tadir-object }/{ is_tadir-obj_name }/|.

  ENDMETHOD.

ENDCLASS.
