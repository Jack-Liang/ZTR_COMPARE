FUNCTION z_abapgit_serialize_rfc.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  TABLES
*"      IT_OBJECTS TYPE  TR_OBJECTS
*"  IMPORTING
*"     VALUE(IV_MAIN_LANG_ONLY) TYPE  FLAG
*"  EXPORTING
*"     VALUE(EV_FILES) TYPE  XSTRING
*"     VALUE(EV_ERRORS) TYPE  XSTRING
*"     VALUE(EV_ABAPGIT_VERSION) TYPE  STRING
*"----------------------------------------------------------------------

  DATA:
    lo_progress  TYPE REF TO lcl_progress_noop,
    lt_tadir     TYPE zif_abapgit_definitions=>ty_tadir_tt,
    ls_tadir     LIKE LINE OF lt_tadir,
    ls_object    LIKE LINE OF it_objects,
    lo_ser       TYPE REF TO zcl_abapgit_tr_serializer,
    lt_files     TYPE zif_abapgit_definitions=>ty_files_item_tt,
    lt_errors    TYPE zcl_abapgit_tr_serializer=>ty_errors.

  " 1. 无 GUI 的进度指示器（RFC 上下文）
  CREATE OBJECT lo_progress.
  zcl_abapgit_progress=>set_instance( lo_progress ).

  " 2. 对象清单（E071 行：PGMID/OBJECT/OBJ_NAME）-> TADIR 表
  LOOP AT it_objects INTO ls_object.
    CLEAR ls_tadir.
    ls_tadir-pgmid    = ls_object-pgmid.
    ls_tadir-object   = ls_object-object.
    ls_tadir-obj_name = ls_object-obj_name.
    APPEND ls_tadir TO lt_tadir.
  ENDLOOP.

  " 3. 用公共序列化类执行（masterlang 缺失时类内部会读 TADIR 补齐）
  CREATE OBJECT lo_ser.
  lt_files  = lo_ser->serialize(
    it_tadir          = lt_tadir
    iv_main_lang_only = iv_main_lang_only ).
  lt_errors = lo_ser->get_errors( ).

  " 4. 数据簇打包：FM 接口只用标准类型，自定义结构放进 XSTRING。
  "    与 abapGit 自带的 Z_ABAPGIT_SERIALIZE_PARALLEL 同一手法；
  "    两侧装有相同版本 abapGit 与本仓库，导入方用相同类型解包
  EXPORT data = lt_files  TO DATA BUFFER ev_files.
  EXPORT data = lt_errors TO DATA BUFFER ev_errors.

  " 5. 返回本系统 abapGit 版本（供调用方比对，版本不一致会产生假差异）
  ev_abapgit_version = zif_abapgit_version=>c_abap_version.

ENDFUNCTION.
