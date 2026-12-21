-module(openapi_pdp_config_object).

-export([encode/1]).

-export_type([openapi_pdp_config_object/0]).

-type openapi_pdp_config_object() ::
    #{
        'id' := binary(),
        'name' := binary()
    }.

-spec encode(openapi_pdp_config_object()) -> map().
encode(#{'id' := _, 'name' := _} = Value) ->
    maps:with(['id', 'name'], Value).
