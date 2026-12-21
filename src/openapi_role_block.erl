-module(openapi_role_block).

-export([encode/1]).

-export_type([openapi_role_block/0]).

-type openapi_role_block() ::
    #{
        'description' => binary(),
        'permissions' => list(),
        'extends' => list()
    }.

-spec encode(openapi_role_block()) -> map().
encode(#{} = Value) ->
    maps:with(['description', 'permissions', 'extends'], Value).
