-module(openapi_role_assignment_create).

-export([encode/1]).

-export_type([openapi_role_assignment_create/0]).

-type openapi_role_assignment_create() ::
    #{
        'role' := binary(),
        'tenant' := binary(),
        'user' := binary()
    }.

-spec encode(openapi_role_assignment_create()) -> map().
encode(#{'role' := _, 'tenant' := _, 'user' := _} = Value) ->
    maps:with(['role', 'tenant', 'user'], Value).
