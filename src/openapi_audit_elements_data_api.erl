-module(openapi_audit_elements_data_api).

-export([elements_list_audit_logs/4, elements_list_audit_logs/5]).

%% @doc List audit logs
%% Lists audit logs for for specific elements config (tenant scope)
-spec elements_list_audit_logs(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
elements_list_audit_logs(Ctx, ProjId, EnvId, ElementsConfigId) ->
    elements_list_audit_logs(Ctx, ProjId, EnvId, ElementsConfigId, #{}).

-spec elements_list_audit_logs(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
elements_list_audit_logs(Ctx, ProjId, EnvId, ElementsConfigId, Optional) ->
    Path = [
        <<"v2">>,
        <<"elements">>,
        ProjId,
        EnvId,
        <<"config">>,
        ElementsConfigId,
        <<"data">>,
        <<"audit_logs">>
    ],
    openapi_utils:request(
        Ctx, get, Path, #{params => ['search', 'page', 'per_page']}, Optional
    ).
