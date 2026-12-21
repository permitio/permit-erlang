-module(openapi_tenant_create).

-export([encode/1]).

-export_type([openapi_tenant_create/0]).

-type openapi_tenant_create() ::
    #{
        'key' := binary(),
        'name' := binary(),
        'description' => binary(),
        'attributes' => map()
    }.

-spec encode(openapi_tenant_create()) -> map().
encode(#{'key' := _, 'name' := _} = Value) ->
    maps:with(['key', 'name', 'description', 'attributes'], Value).
