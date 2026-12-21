-module(openapi_opa_decision_log).

-export([encode/1]).

-export_type([openapi_opa_decision_log/0]).

-type openapi_opa_decision_log() ::
    #{
        'decision_id' := binary(),
        'labels' := openapi_labels:openapi_labels(),
        'run_id' => binary(),
        'timestamp' := binary(),
        'path' => binary(),
        'input' => map(),
        'result' => map()
    }.

-spec encode(openapi_opa_decision_log()) -> map().
encode(#{'decision_id' := _, 'labels' := _, 'timestamp' := _} = Value) ->
    maps:with(
        ['decision_id', 'labels', 'run_id', 'timestamp', 'path', 'input', 'result'], Value
    ).
