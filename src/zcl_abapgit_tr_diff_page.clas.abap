"--------------------------------------------------------------------
" TR Compare: diff page reusing the abapGit HTML diff view
"
" 继承 ZCL_ABAPGIT_GUI_PAGE_DIFF_BASE（abapGit diff 页面的基类），
" 但不绑定任何 abapGit 仓库：构造时不传 repo key，由本类直接用
" "本地系统文件 vs 远端系统文件"构造 mt_diff_files（通过受保护
" 的 append_diff 复用全部 diff 计算、菜单、渲染逻辑）。
"
" 重写 refresh*：基类实现依赖仓库对象，这里改为内存重算。
"--------------------------------------------------------------------
CLASS zcl_abapgit_tr_diff_page DEFINITION
  PUBLIC
  INHERITING FROM zcl_abapgit_gui_page_diff_base
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.

    CLASS-METHODS create
      IMPORTING
        it_local        TYPE zif_abapgit_definitions=>ty_files_item_tt
        it_remote       TYPE zif_abapgit_git_definitions=>ty_files_tt
        it_status       TYPE zif_abapgit_definitions=>ty_results_tt
        iv_page_title   TYPE clike DEFAULT 'TR Diff'
      RETURNING
        VALUE(ri_page)  TYPE REF TO zif_abapgit_gui_renderable
      RAISING zcx_abapgit_exception.

    METHODS constructor
      IMPORTING
        it_local      TYPE zif_abapgit_definitions=>ty_files_item_tt
        it_remote     TYPE zif_abapgit_git_definitions=>ty_files_tt
        it_status     TYPE zif_abapgit_definitions=>ty_results_tt
      RAISING zcx_abapgit_exception.

  PROTECTED SECTION.

    METHODS refresh                    REDEFINITION.
    METHODS refresh_full               REDEFINITION.
    METHODS refresh_local              REDEFINITION.
    METHODS refresh_local_object       REDEFINITION.

  PRIVATE SECTION.

    DATA:
      mt_local  TYPE zif_abapgit_definitions=>ty_files_item_tt,
      mt_remote TYPE zif_abapgit_git_definitions=>ty_files_tt,
      mt_status TYPE zif_abapgit_definitions=>ty_results_tt.

    METHODS recalculate
      RAISING zcx_abapgit_exception.

ENDCLASS.



CLASS zcl_abapgit_tr_diff_page IMPLEMENTATION.


  METHOD create.

    DATA:
      lo_component TYPE REF TO zcl_abapgit_tr_diff_page,
      lv_title     TYPE string.

    lv_title = iv_page_title.

    CREATE OBJECT lo_component
      EXPORTING
        it_local  = it_local
        it_remote = it_remote
        it_status = it_status.

    ri_page = zcl_abapgit_gui_page_hoc=>create(
      iv_page_title         = lv_title
      iv_page_layout        = get_page_layout( )
      ii_page_menu_provider = lo_component
      ii_child_component    = lo_component ).

  ENDMETHOD.


  METHOD constructor.

    " 不传 repo key -> 基类不会访问仓库、不自动计算 diff
    super->constructor( ).

    mt_local  = it_local.
    mt_remote = it_remote.
    mt_status = it_status.

    recalculate( ).

    IF lines( mt_diff_files ) = 0.
      zcx_abapgit_exception=>raise(
        'There are no differences between the two systems' ).
    ENDIF.

  ENDMETHOD.


  METHOD recalculate.

    DATA ls_status LIKE LINE OF mt_status.

    CLEAR mt_diff_files.

    " 复用基类的 append_diff：状态计算、diff 引擎、changed_by、
    " 文件类型识别（abap/xml/binary）等全部逻辑
    LOOP AT mt_status INTO ls_status WHERE match = abap_false.
      append_diff(
        it_remote = mt_remote
        it_local  = mt_local
        is_status = ls_status ).
    ENDLOOP.

  ENDMETHOD.


  METHOD refresh.

    " 基类实现会走 get_files_and_status -> mi_repo（未绑定会 dump），
    " 视图选项（忽略缩进/注释/大小写）切换时改为内存重算
    recalculate( ).

  ENDMETHOD.


  METHOD refresh_full.
    RETURN. " 无仓库可刷新；数据快照在页面构造时已固定
  ENDMETHOD.


  METHOD refresh_local.
    RETURN.
  ENDMETHOD.


  METHOD refresh_local_object.
    RETURN.
  ENDMETHOD.

ENDCLASS.
