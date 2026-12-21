-module(openapi_audit_logs_api).

-export([
    get_detailed_audit_log/4, get_detailed_audit_log/5,
    list_audit_logs/3, list_audit_logs/4
]).

%% @doc Get detailed audit log

-spec get_detailed_audit_log(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
get_detailed_audit_log(Ctx, ProjId, EnvId, LogId) ->
    get_detailed_audit_log(Ctx, ProjId, EnvId, LogId, #{}).

-spec get_detailed_audit_log(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
get_detailed_audit_log(Ctx, ProjId, EnvId, LogId, Optional) ->
    Path = [<<"v2">>, <<"pdps">>, ProjId, EnvId, <<"audit_logs">>, LogId],
    openapi_utils:request(Ctx, get, Path, #{}, Optional).

%% @doc List Audit Logs

-spec list_audit_logs(ctx:t(), binary(), binary()) -> openapi_utils:result().
list_audit_logs(Ctx, ProjId, EnvId) ->
    list_audit_logs(Ctx, ProjId, EnvId, #{}).

-spec list_audit_logs(ctx:t(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
list_audit_logs(Ctx, ProjId, EnvId, Optional) ->
    Path = [<<"v2">>, <<"pdps">>, ProjId, EnvId, <<"audit_logs">>],
    openapi_utils:request(
        Ctx,
        get,
        Path,
        #{
            params => [
                'pdp_id',
                'users',
                'decision',
                'resources',
                'tenant',
                'action',
                'timestamp_from',
                'timestamp_to',
                'page',
                'per_page'
            ]
        },
        Optional
    ).
