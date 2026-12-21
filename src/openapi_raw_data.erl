-module(openapi_raw_data).

-export([encode/1]).

-export_type([openapi_raw_data/0]).

-type openapi_raw_data() ::
    #{
        'engine' => openapi_engine:openapi_engine(),
        'decision_id' := binary(),
        'labels' := openapi_opa_labels:openapi_opa_labels(),
        'timestamp' := binary(),
        'path' := binary(),
        'input' => term(),
        'result' => term(),
        'metrics' := openapi_opa_metrics:openapi_opa_metrics()
    }.

-spec encode(openapi_raw_data()) -> map().
encode(
    #{'decision_id' := _, 'labels' := _, 'timestamp' := _, 'path' := _, 'metrics' := _} = Value
) ->
    maps:with(
        ['engine', 'decision_id', 'labels', 'timestamp', 'path', 'input', 'result', 'metrics'],
        Value
    ).
