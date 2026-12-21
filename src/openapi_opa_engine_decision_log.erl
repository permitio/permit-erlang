-module(openapi_opa_engine_decision_log).

-export([encode/1]).

-export_type([openapi_opa_engine_decision_log/0]).

-type openapi_opa_engine_decision_log() ::
    #{
        'engine' => binary(),
        'decision_id' := binary(),
        'labels' := openapi_opa_labels:openapi_opa_labels(),
        'timestamp' := binary(),
        'path' := binary(),
        'input' => term(),
        'result' => term(),
        'metrics' := openapi_opa_metrics:openapi_opa_metrics()
    }.

-spec encode(openapi_opa_engine_decision_log()) -> map().
encode(
    #{'decision_id' := _, 'labels' := _, 'timestamp' := _, 'path' := _, 'metrics' := _} = Value
) ->
    maps:with(
        ['engine', 'decision_id', 'labels', 'timestamp', 'path', 'input', 'result', 'metrics'],
        Value
    ).
