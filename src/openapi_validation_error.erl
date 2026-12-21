-module(openapi_validation_error).

-export([encode/1]).

-export_type([openapi_validation_error/0]).

-type openapi_validation_error() ::
    #{
        'loc' := list(),
        'msg' := binary(),
        'type' := binary()
    }.

-spec encode(openapi_validation_error()) -> map().
encode(#{'loc' := _, 'msg' := _, 'type' := _} = Value) ->
    maps:with(['loc', 'msg', 'type'], Value).
