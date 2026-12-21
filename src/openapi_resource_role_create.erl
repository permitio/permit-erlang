-module(openapi_resource_role_create).

-export([encode/1]).

-export_type([openapi_resource_role_create/0]).

-type openapi_resource_role_create() ::
    #{
        'key' := binary(),
        'name' := binary(),
        'description' => binary(),
        'permissions' => list(),
        'extends' => list()
    }.

-spec encode(openapi_resource_role_create()) -> map().
encode(#{'key' := _, 'name' := _} = Value) ->
    maps:with(['key', 'name', 'description', 'permissions', 'extends'], Value).
