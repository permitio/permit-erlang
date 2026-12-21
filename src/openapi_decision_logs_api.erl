-module(openapi_decision_logs_api).

-export([list_pdp_decision_logs/4, list_pdp_decision_logs/5]).

%% @doc List PDP Decisions

-spec list_pdp_decision_logs(ctx:t(), binary(), binary(), binary()) -> openapi_utils:result().
list_pdp_decision_logs(Ctx, ProjId, EnvId, PdpId) ->
    list_pdp_decision_logs(Ctx, ProjId, EnvId, PdpId, #{}).

-spec list_pdp_decision_logs(ctx:t(), binary(), binary(), binary(), openapi_utils:options()) ->
    openapi_utils:result().
list_pdp_decision_logs(Ctx, ProjId, EnvId, PdpId, Optional) ->
    Path = [<<"v2">>, <<"pdps">>, ProjId, EnvId, <<"decision-logs">>, PdpId],
    openapi_utils:request(
        Ctx,
        get,
        Path,
        #{
            params => [
                'users',
                'approved',
                'resources',
                'timestamp_from',
                'timestamp_to',
                'page',
                'per_page'
            ]
        },
        Optional
    ).
