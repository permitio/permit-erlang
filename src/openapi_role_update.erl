-module(openapi_role_update).

-export([encode/1]).

-export_type([openapi_role_update/0]).

-type openapi_role_update() ::
    #{
        'name' => binary(),
        'description' => binary(),
        'permissions' => list(),
        'extends' => list()
    }.

-spec encode(openapi_role_update()) -> map().
encode(#{} = Value) ->
    maps:with(['name', 'description', 'permissions', 'extends'], Value).
