-module(openapi_labels).

-export([encode/1]).

-export_type([openapi_labels/0]).

-type openapi_labels() ::
    #{
        'id' := binary(),
        'version' := binary()
    }.

-spec encode(openapi_labels()) -> map().
encode(#{'id' := _, 'version' := _} = Value) ->
    maps:with(['id', 'version'], Value).
