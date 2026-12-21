-module(openapi_decision_logs_ingress_api).

-export([insert_opa_decision_logs/2, insert_opa_decision_logs/3]).

%% @doc OPA Decision Logs Ingress
%% This ingress endpoint captures OPA decision logs.
-spec insert_opa_decision_logs(ctx:t(), list()) -> openapi_utils:result().
insert_opa_decision_logs(Ctx, RequestBody) ->
    insert_opa_decision_logs(Ctx, RequestBody, #{}).

-spec insert_opa_decision_logs(ctx:t(), list(), openapi_utils:options()) ->
    openapi_utils:result().
insert_opa_decision_logs(Ctx, RequestBody, Optional) ->
    Path = [<<"v2">>, <<"decision-logs">>, <<"ingress">>],
    openapi_utils:request(Ctx, post, Path, #{body => RequestBody}, Optional).
