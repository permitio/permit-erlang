-module(openapi_resource_instance_create).

-export([encode/1]).

-export_type([openapi_resource_instance_create/0]).

-type openapi_resource_instance_create() ::
    #{
        'key' := binary(),
        'tenant' => binary(),
        'resource' := binary(),
        'attributes' => map()
    }.

-spec encode(openapi_resource_instance_create()) -> map().
encode(#{'key' := _, 'resource' := _} = Value) ->
    maps:with(['key', 'tenant', 'resource', 'attributes'], Value).
