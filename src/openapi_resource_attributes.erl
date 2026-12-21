-module(openapi_resource_attributes).

-export([encode/1]).

-export_type([openapi_resource_attributes/0]).

-type openapi_resource_attributes() ::
    #{
        'type' := openapi_attribute_type:openapi_attribute_type(),
        'key' := binary()
    }.

-spec encode(openapi_resource_attributes()) -> map().
encode(#{'type' := _, 'key' := _} = Value) ->
    maps:with(['type', 'key'], Value).
