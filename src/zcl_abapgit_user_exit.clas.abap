"--------------------------------------------------------------------
" TR Compare: abapGit 用户出口
"
" abapGit 启动时按类名动态实例化 ZCL_ABAPGIT_USER_EXIT 并把所有
" 事件先交给它处理。本出口只拦截 TR Compare 的显示动作，把预构建
" 的 diff 页面交给标准 abapGit GUI 渲染（on_event 在路由器之前被
" 调用，见 zcl_abapgit_gui=>handle_action）。
"
" 注意：若系统里已有同名的用户出口类，请把 on_event 的逻辑手工
" 合并进去，不要重复创建。
"--------------------------------------------------------------------
CLASS zcl_abapgit_user_exit DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.

    INTERFACES zif_abapgit_exit.

ENDCLASS.



CLASS zcl_abapgit_user_exit IMPLEMENTATION.


  METHOD zif_abapgit_exit~on_event.

    IF ii_event->mv_action = zcl_abapgit_tr_compare=>c_show_action.
      rs_handled-page = zcl_abapgit_tr_compare=>take_pending_page( ).
      IF rs_handled-page IS BOUND.
        rs_handled-state = zcl_abapgit_gui=>c_event_state-new_page.
      ENDIF.
    ENDIF.

  ENDMETHOD.


  METHOD zif_abapgit_exit~adjust_commit_message.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~adjust_display_commit_url.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~adjust_display_filename.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~allow_sap_objects.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~change_committer_info.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~change_password_popup_username.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~change_local_host.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~change_max_parallel_processes.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~change_proxy_authentication.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~change_proxy_port.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~change_proxy_url.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~change_rfc_server_group.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~change_supported_data_objects.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~change_supported_object_types.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~change_tadir.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~create_http_client.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~custom_serialize_abap_clif.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~deserialize_postprocess.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~determine_transport_request.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~enable_adjust_commit_message.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~enhance_any_toolbar.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~enhance_repo_toolbar.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~get_ci_tests.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~get_ssl_id.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~http_client.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~pre_calculate_repo_status.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~serialize_postprocess.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~validate_before_push.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~validate_after_push.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~wall_message_list.
    RETURN.
  ENDMETHOD.


  METHOD zif_abapgit_exit~wall_message_repo.
    RETURN.
  ENDMETHOD.

ENDCLASS.
