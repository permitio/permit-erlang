-module(openapi_opa_labels).

-export([encode/1]).

-export_type([openapi_opa_labels/0]).

-type openapi_opa_labels() ::
    #{
        'id' := binary(),
        'version' := binary()
    }.

-spec encode(openapi_opa_labels()) -> map().
encode(#{'id' := _, 'version' := _} = Value) ->
    maps:with(['id', 'version'], Value).
