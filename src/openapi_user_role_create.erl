-module(openapi_user_role_create).

-export([encode/1]).

-export_type([openapi_user_role_create/0]).

-type openapi_user_role_create() ::
    #{
        'role' := binary(),
        'tenant' := binary()
    }.

-spec encode(openapi_user_role_create()) -> map().
encode(#{'role' := _, 'tenant' := _} = Value) ->
    maps:with(['role', 'tenant'], Value).
