FUNCTION-POOL zabapgit_rfc_ser.             "MESSAGE-ID ..

* 本函数组不定义 FM 接口类型：
* FM 参数全部使用全版本通用的类型（TABLES E071 / FLAG / XSTRING / STRING），
* 文件与错误信息用数据簇（EXPORT ... TO DATA BUFFER）打包在 XSTRING 里传输，
* 避免"类型不被 FM 接口接受"的激活错误（函数组局部类型、ABAP_BOOL 等均会被拒）。
* 解包方需具备相同类型（两侧 abapGit 版本一致的 ty_files_item_tt /
* 本仓库 zcl_abapgit_tr_serializer=>ty_errors），见 ZCL_ABAPGIT_TR_COMPARE。

* RFC 上下文中没有 SAP GUI，注入无操作的进度指示器，
* 避免 abapGit 序列化时调用 SAPGUI_PROGRESS_INDICATOR
CLASS lcl_progress_noop DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES zif_abapgit_progress.
ENDCLASS.

CLASS lcl_progress_noop IMPLEMENTATION.

  METHOD zif_abapgit_progress~show.
    RETURN. " no GUI in RFC context
  ENDMETHOD.

  METHOD zif_abapgit_progress~off.
    RETURN.
  ENDMETHOD.

  METHOD zif_abapgit_progress~set_total.
    RETURN.
  ENDMETHOD.

ENDCLASS.
