"--------------------------------------------------------------------
" TR Compare: orchestrator
"
" 流程：
"   1. 按传输请求号取对象清单（zcl_abapgit_transport=>to_tadir）
"   2. 本地系统：用 ZCL_ABAPGIT_TR_SERIALIZER 序列化
"   3. 远端系统：RFC 调用 Z_ABAPGIT_SERIALIZE_RFC 序列化同一批对象
"      （FM 接口只用标准类型，文件/错误经数据簇打包在 XSTRING 中传输）
"   4. 按 path+filename 做并集，计算 match/lstate/rstate
"   5. 用 ZCL_ABAPGIT_TR_DIFF_PAGE（abapGit diff 页面子类）展示
"   6. 自建 zcl_abapgit_gui 实例承载页面（不经过 abapGit 标准路由器）
"--------------------------------------------------------------------
CLASS zcl_abapgit_tr_compare DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.

    " 交给 ZCL_ABAPGIT_USER_EXIT 拦截的自定义动作
    CONSTANTS c_show_action TYPE string VALUE 'ztrdiff_show'.

    " path+filename -> 对象（远端文件表不含 item，用此表补对象信息）
    TYPES:
      BEGIN OF ty_file_obj,
        path     TYPE string,
        filename TYPE string,
        obj_type TYPE tadir-object,
        obj_name TYPE tadir-obj_name,
      END OF ty_file_obj,
      ty_file_objs TYPE SORTED TABLE OF ty_file_obj WITH UNIQUE KEY path filename.

    CLASS-METHODS run
      IMPORTING
        iv_trkorr         TYPE trkorr
        iv_rfcdest        TYPE rfcdest
        iv_main_lang_only TYPE abap_bool DEFAULT abap_true
      RAISING zcx_abapgit_exception.

    " 出口类回调：取出待显示页面（一次性）
    CLASS-METHODS take_pending_page
      RETURNING
        VALUE(ri_page) TYPE REF TO zif_abapgit_gui_renderable.

    " 报告 dynpro 的退出命令调用：返回 abap_true 表示 GUI 已关闭
    CLASS-METHODS back_and_free
      RETURNING
        VALUE(rv_closed) TYPE abap_bool.

    CLASS-METHODS set_focus_to_gui
      RAISING zcx_abapgit_exception.

    CLASS-METHODS get_messages
      RETURNING
        VALUE(rt_messages) TYPE string_table.

  PRIVATE SECTION.

    CLASS-DATA:
      go_gui          TYPE REF TO zcl_abapgit_gui,
      go_pending_page TYPE REF TO zif_abapgit_gui_renderable,
      gt_messages     TYPE string_table.

    CLASS-METHODS:
      call_remote_serializer
        IMPORTING
          it_tadir          TYPE zif_abapgit_definitions=>ty_tadir_tt
          iv_rfcdest        TYPE rfcdest
          iv_main_lang_only TYPE abap_bool
        EXPORTING
          et_files          TYPE zif_abapgit_git_definitions=>ty_files_tt
          et_obj_map        TYPE ty_file_objs
          et_errors         TYPE zcl_abapgit_tr_serializer=>ty_errors
          ev_version        TYPE string
        RAISING zcx_abapgit_exception,

      build_status
        IMPORTING
          it_local      TYPE zif_abapgit_definitions=>ty_files_item_tt
          it_remote     TYPE zif_abapgit_git_definitions=>ty_files_tt
          it_obj_map    TYPE ty_file_objs
        RETURNING
          VALUE(rt_status) TYPE zif_abapgit_definitions=>ty_results_tt,

      add_message
        IMPORTING
          iv_message TYPE clike,

      open_gui
        RAISING zcx_abapgit_exception.

ENDCLASS.



CLASS zcl_abapgit_tr_compare IMPLEMENTATION.


  METHOD run.

    DATA:
      lt_tadir      TYPE zif_abapgit_definitions=>ty_tadir_tt,
      lo_ser        TYPE REF TO zcl_abapgit_tr_serializer,
      lt_local      TYPE zif_abapgit_definitions=>ty_files_item_tt,
      lt_err_local  TYPE zcl_abapgit_tr_serializer=>ty_errors,
      lt_remote     TYPE zif_abapgit_git_definitions=>ty_files_tt,
      lt_obj_map    TYPE ty_file_objs,
      lt_err_remote TYPE zcl_abapgit_tr_serializer=>ty_errors,
      lt_status     TYPE zif_abapgit_definitions=>ty_results_tt,
      lv_ver_remote TYPE string,
      lv_ver_local  TYPE string,
      lv_title      TYPE string,
      lv_diffs      TYPE i,
      li_page       TYPE REF TO zif_abapgit_gui_renderable,
      ls_err        LIKE LINE OF lt_err_local,
      ls_rerr       LIKE LINE OF lt_err_remote,
      ls_stat       LIKE LINE OF lt_status.

    " ---- 1. 传输请求对象清单 ------------------------------------
    lt_tadir = zcl_abapgit_transport=>to_tadir( iv_trkorr = iv_trkorr ).

    IF lines( lt_tadir ) = 0.
      zcx_abapgit_exception=>raise(
        |Transport request { iv_trkorr } contains no serializable objects| ).
    ENDIF.

    " ---- 2. 本地序列化 -----------------------------------------
    CREATE OBJECT lo_ser.
    lt_local     = lo_ser->serialize(
      it_tadir          = lt_tadir
      iv_main_lang_only = iv_main_lang_only ).
    lt_err_local = lo_ser->get_errors( ).

    LOOP AT lt_err_local INTO ls_err.
      add_message( |LOCAL { ls_err-obj_type } { ls_err-obj_name }: { ls_err-message }| ).
    ENDLOOP.

    " ---- 3. 远端序列化（RFC）-----------------------------------
    call_remote_serializer(
      EXPORTING
        it_tadir          = lt_tadir
        iv_rfcdest        = iv_rfcdest
        iv_main_lang_only = iv_main_lang_only
      IMPORTING
        et_files          = lt_remote
        et_obj_map        = lt_obj_map
        et_errors         = lt_err_remote
        ev_version        = lv_ver_remote ).

    LOOP AT lt_err_remote INTO ls_rerr.
      add_message( |REMOTE { ls_rerr-obj_type } { ls_rerr-obj_name }: { ls_rerr-message }| ).
    ENDLOOP.

    " ---- 4. abapGit 版本一致性检查 ------------------------------
    lv_ver_local = zif_abapgit_version=>c_abap_version.
    IF lv_ver_remote IS NOT INITIAL AND lv_ver_remote <> lv_ver_local.
      add_message(
        |WARNING: abapGit version mismatch (local { lv_ver_local }, remote { lv_ver_remote }).|
        && ' Serialization formats may differ and produce false diffs.' ).
    ENDIF.

    " ---- 5. 差异状态 -------------------------------------------
    lt_status = build_status(
      it_local   = lt_local
      it_remote  = lt_remote
      it_obj_map = lt_obj_map ).

    LOOP AT lt_status INTO ls_stat WHERE match = abap_false.
      lv_diffs = lv_diffs + 1.
    ENDLOOP.

    add_message(
      |Request { iv_trkorr }: { lines( lt_tadir ) } objects,|
      && | { lines( lt_local ) } local files, { lines( lt_remote ) } remote files,|
      && | { lv_diffs } file differences.| ).

    " ---- 6. 打开 abapGit HTML diff 页面 ------------------------
    lv_title = |TR { iv_trkorr }: { sy-sysid } vs { iv_rfcdest }|.

    li_page = zcl_abapgit_tr_diff_page=>create(
      it_local      = lt_local
      it_remote     = lt_remote
      it_status     = lt_status
      iv_page_title = lv_title ).

    " 页面交给用户出口（ZCL_ABAPGIT_USER_EXIT），由标准 abapGit GUI
    " 以自定义动作 ztrdiff_show 打开（出口在路由器之前拦截事件）
    go_pending_page = li_page.

    open_gui( ).

  ENDMETHOD.


  METHOD take_pending_page.
    ri_page = go_pending_page.
    CLEAR go_pending_page.
  ENDMETHOD.


  METHOD call_remote_serializer.

    DATA:
      lt_objects      TYPE STANDARD TABLE OF e071,
      ls_object       LIKE LINE OF lt_objects,
      lv_files_x      TYPE xstring,
      lv_errors_x     TYPE xstring,
      lv_msg          TYPE c LENGTH 255,  " MESSAGE 加法要求 C/N/D/T，不允许 STRING
      lt_remote_items TYPE zif_abapgit_definitions=>ty_files_item_tt,
      ls_item         LIKE LINE OF lt_remote_items,
      ls_remote       LIKE LINE OF et_files,
      ls_map          LIKE LINE OF et_obj_map,
      ls_tadir        LIKE LINE OF it_tadir.

    LOOP AT it_tadir INTO ls_tadir.
      CLEAR ls_object.
      ls_object-pgmid    = ls_tadir-pgmid.
      ls_object-object   = ls_tadir-object.
      ls_object-obj_name = ls_tadir-obj_name.
      APPEND ls_object TO lt_objects.
    ENDLOOP.

    " FM 接口全部为通用类型（TABLES E071 / FLAG / XSTRING / STRING），
    " 文件与错误在远端经 EXPORT ... TO DATA BUFFER 打包
    CALL FUNCTION 'Z_ABAPGIT_SERIALIZE_RFC'
      DESTINATION iv_rfcdest
      EXPORTING
        iv_main_lang_only   = iv_main_lang_only
      IMPORTING
        ev_files            = lv_files_x
        ev_errors           = lv_errors_x
        ev_abapgit_version  = ev_version
      TABLES
        it_objects          = lt_objects
      EXCEPTIONS
        system_failure         = 1 MESSAGE lv_msg
        communication_failure  = 2 MESSAGE lv_msg
        OTHERS                 = 3.

    IF sy-subrc <> 0.
      IF lv_msg IS INITIAL.
        lv_msg = |RFC call to Z_ABAPGIT_SERIALIZE_RFC failed ({ sy-subrc })|.
      ENDIF.
      zcx_abapgit_exception=>raise(
        |RFC destination { iv_rfcdest }: { lv_msg }| ).
    ENDIF.

    " 数据簇解包：要求两侧 abapGit 版本一致（ty_files_item_tt 同构）
    IMPORT data = lt_remote_items FROM DATA BUFFER lv_files_x.
    IF sy-subrc <> 0.
      zcx_abapgit_exception=>raise(
        'Cannot unpack remote files (abapGit version mismatch?)' ).
    ENDIF.

    IMPORT data = et_errors FROM DATA BUFFER lv_errors_x.

    LOOP AT lt_remote_items INTO ls_item.
      CLEAR ls_remote.
      ls_remote-path     = ls_item-file-path.
      ls_remote-filename = ls_item-file-filename.
      ls_remote-data     = ls_item-file-data.
      APPEND ls_remote TO et_files.

      CLEAR ls_map.
      ls_map-path     = ls_item-file-path.
      ls_map-filename = ls_item-file-filename.
      ls_map-obj_type = ls_item-item-obj_type.
      ls_map-obj_name = ls_item-item-obj_name.
      INSERT ls_map INTO TABLE et_obj_map.
    ENDLOOP.

  ENDMETHOD.


  METHOD build_status.

    DATA:
      ls_status LIKE LINE OF rt_status,
      ls_local  LIKE LINE OF it_local,
      ls_remote LIKE LINE OF it_remote,
      ls_map    LIKE LINE OF it_obj_map.

    " 本地存在的文件
    LOOP AT it_local INTO ls_local.

      CLEAR ls_status.
      ls_status-obj_type = ls_local-item-obj_type.
      ls_status-obj_name = ls_local-item-obj_name.
      ls_status-path     = ls_local-file-path.
      ls_status-filename = ls_local-file-filename.

      READ TABLE it_remote INTO ls_remote
        WITH KEY path = ls_local-file-path
                 filename = ls_local-file-filename.
      IF sy-subrc = 0.
        IF ls_remote-data = ls_local-file-data.
          ls_status-match = abap_true.
        ELSE.
          ls_status-lstate = zif_abapgit_definitions=>c_state-modified.
          ls_status-rstate = zif_abapgit_definitions=>c_state-modified.
        ENDIF.
      ELSE.
        " 仅本地（本系统）存在
        ls_status-lstate = zif_abapgit_definitions=>c_state-added.
      ENDIF.

      APPEND ls_status TO rt_status.

    ENDLOOP.

    " 仅远端存在的文件
    LOOP AT it_remote INTO ls_remote.

      READ TABLE rt_status TRANSPORTING NO FIELDS
        WITH KEY path = ls_remote-path
                 filename = ls_remote-filename.
      IF sy-subrc <> 0.

        CLEAR ls_status.
        ls_status-path     = ls_remote-path.
        ls_status-filename = ls_remote-filename.

        READ TABLE it_obj_map INTO ls_map
          WITH TABLE KEY path = ls_remote-path
                         filename = ls_remote-filename.
        IF sy-subrc = 0.
          ls_status-obj_type = ls_map-obj_type.
          ls_status-obj_name = ls_map-obj_name.
        ENDIF.

        ls_status-rstate = zif_abapgit_definitions=>c_state-added.
        APPEND ls_status TO rt_status.

      ENDIF.

    ENDLOOP.

    SORT rt_status BY path ASCENDING filename ASCENDING.

  ENDMETHOD.


  METHOD open_gui.

    " 使用标准 abapGit GUI（factory 单例）。go_home 触发自定义动作
    " c_show_action，用户出口 ZCL_ABAPGIT_USER_EXIT 在路由器之前拦截，
    " 把 go_pending_page 作为新页面打开——避免在生产代码里引用
    " FOR TESTING 的 injector、也避免自建 GUI 与 factory 单例冲突
    go_gui = zcl_abapgit_ui_factory=>get_gui( ).

    go_gui->go_home( c_show_action ).

  ENDMETHOD.


  METHOD back_and_free.

    IF go_gui IS NOT BOUND.
      rv_closed = abap_true.
      RETURN.
    ENDIF.

    rv_closed = go_gui->back( iv_graceful = abap_true ).

    IF rv_closed = abap_true.
      go_gui->free( ).
      CLEAR go_gui.
    ENDIF.

  ENDMETHOD.


  METHOD set_focus_to_gui.
    IF go_gui IS BOUND.
      go_gui->set_focus( ).
    ENDIF.
  ENDMETHOD.


  METHOD get_messages.
    rt_messages = gt_messages.
  ENDMETHOD.


  METHOD add_message.
    DATA lv_message LIKE LINE OF gt_messages.
    lv_message = iv_message.
    APPEND lv_message TO gt_messages.
  ENDMETHOD.

ENDCLASS.
