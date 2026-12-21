-module(openapi_dummy_engine_model).

-export([encode/1]).

-export_type([openapi_dummy_engine_model/0]).

-type openapi_dummy_engine_model() ::
    #{
        'engine' => openapi_engine:openapi_engine(),
        'timestamp' => binary()
    }.

-spec encode(openapi_dummy_engine_model()) -> map().
encode(#{} = Value) ->
    maps:with(['engine', 'timestamp'], Value).
