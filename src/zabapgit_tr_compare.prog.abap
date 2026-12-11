"--------------------------------------------------------------------
" 报告 ZABAPGIT_TR_COMPARE —— 按传输请求做跨系统代码比对（本地系统）
"
" 选择屏幕：传输请求号 + RFC 目标（远端系统）
" 执行后用 abapGit 的 HTML diff 页面展示两系统序列化文件差异。
" 消息/摘要输出在 GUI 关闭后的列表上。
"
" 依赖：abapGit 开发者版 + 类 ZCL_ABAPGIT_TR_SERIALIZER /
"       ZCL_ABAPGIT_TR_DIFF_PAGE / ZCL_ABAPGIT_TR_COMPARE
" 远端：函数组 ZABAPGIT_RFC_SER（FM Z_ABAPGIT_SERIALIZE_RFC）
"       + ZCL_ABAPGIT_TR_SERIALIZER + abapGit 开发者版
"--------------------------------------------------------------------
REPORT zabapgit_tr_compare LINE-SIZE 200.

" 承载 abapGit HTML GUI 的哑屏幕（与 abapGit 报告 zabapgit 相同手法）
SELECTION-SCREEN BEGIN OF SCREEN 1001.
SELECTION-SCREEN END OF SCREEN 1001.

PARAMETERS:
  p_trkorr TYPE trkorr OBLIGATORY,
  p_rfc    TYPE rfcdes-rfcdest OBLIGATORY,
  p_mlonly TYPE abap_bool AS CHECKBOX DEFAULT 'X'.

*----------------------------------------------------------------------*
AT SELECTION-SCREEN ON VALUE-REQUEST FOR p_trkorr.

  TRY.
      p_trkorr = zcl_abapgit_ui_factory=>get_popups( )->popup_to_select_transport( ).
    CATCH cx_root ##NO_HANDLER.
  ENDTRY.

*----------------------------------------------------------------------*
AT SELECTION-SCREEN ON VALUE-REQUEST FOR p_rfc.

  PERFORM f4_rfcdest CHANGING p_rfc.

*----------------------------------------------------------------------*
AT SELECTION-SCREEN OUTPUT.

  IF sy-dynnr = '1001'.
    TRY.
        zcl_abapgit_tr_compare=>set_focus_to_gui( ).
      CATCH cx_root ##NO_HANDLER.
    ENDTRY.
  ENDIF.

*----------------------------------------------------------------------*
* SAP 后退/退出命令重定向（仅针对承载 GUI 的 1001）
AT SELECTION-SCREEN ON EXIT-COMMAND.

  IF sy-dynnr = '1001'.
    PERFORM exit_gui.
  ENDIF.

*----------------------------------------------------------------------*
START-OF-SELECTION.

  PERFORM run.

*----------------------------------------------------------------------*
END-OF-SELECTION.

  PERFORM output_messages.

*----------------------------------------------------------------------*
FORM run.

  DATA:
    lx_error   TYPE REF TO zcx_abapgit_exception,
    lv_message TYPE string.

  TRY.
      zcl_abapgit_tr_compare=>run(
        iv_trkorr         = p_trkorr
        iv_rfcdest        = p_rfc
        iv_main_lang_only = p_mlonly ).

      " GUI 已打开，切换到承载屏幕（用户退出后返回列表）
      CALL SELECTION-SCREEN 1001.

    CATCH zcx_abapgit_exception INTO lx_error.
      lv_message = lx_error->get_text( ).
      MESSAGE lv_message TYPE 'I'.
  ENDTRY.

ENDFORM.

*----------------------------------------------------------------------*
FORM exit_gui.

  DATA lv_closed TYPE abap_bool.

  lv_closed = zcl_abapgit_tr_compare=>back_and_free( ).

  IF lv_closed = abap_false.
    " 页面栈未退尽，继续留在 GUI
    LEAVE TO SCREEN 1001.
  ENDIF.
  " 已关闭：返回调用点，程序继续走到列表输出

ENDFORM.

*----------------------------------------------------------------------*
FORM output_messages.

  DATA:
    lt_messages TYPE string_table,
    lv_message  LIKE LINE OF lt_messages.

  lt_messages = zcl_abapgit_tr_compare=>get_messages( ).

  IF lines( lt_messages ) = 0.
    RETURN.
  ENDIF.

  WRITE: / 'Messages:' COLOR COL_HEADING.
  SKIP.
  LOOP AT lt_messages INTO lv_message.
    WRITE: / lv_message.
  ENDLOOP.

ENDFORM.

*----------------------------------------------------------------------*
FORM f4_rfcdest CHANGING cv_rfcdest TYPE rfcdes-rfcdest.

  DATA:
    BEGIN OF ls_dest,
      rfcdest TYPE rfcdes-rfcdest,
      rfctype TYPE rfcdes-rfctype,
    END OF ls_dest,
    lt_dests   LIKE STANDARD TABLE OF ls_dest,
    lt_columns TYPE zif_abapgit_popups=>ty_alv_column_tt,
    ls_column  LIKE LINE OF lt_columns.

  FIELD-SYMBOLS <ls_dest> LIKE LINE OF lt_dests.

  SELECT rfcdest rfctype
    FROM rfcdes
    INTO TABLE lt_dests
    WHERE rfctype = '3'.          " ABAP 连接

  IF sy-subrc <> 0 OR lines( lt_dests ) = 0.
    RETURN.
  ENDIF.

  ls_column-name = 'RFCDEST'.
  ls_column-text = 'Destination'.
  APPEND ls_column TO lt_columns.
  CLEAR ls_column.
  ls_column-name = 'RFCTYPE'.
  ls_column-text = 'Type'.
  APPEND ls_column TO lt_columns.

  TRY.
      zcl_abapgit_ui_factory=>get_popups( )->popup_to_select_from_list(
        EXPORTING
          it_list               = lt_dests
          iv_title              = 'RFC Destinations (type 3)'
          iv_selection_mode     = if_salv_c_selection_mode=>single
          it_columns_to_display = lt_columns
        IMPORTING
          et_list               = lt_dests ).

      READ TABLE lt_dests INDEX 1 ASSIGNING <ls_dest>.
      IF sy-subrc = 0.
        cv_rfcdest = <ls_dest>-rfcdest.
      ENDIF.

    CATCH cx_root ##NO_HANDLER.
  ENDTRY.

ENDFORM.
