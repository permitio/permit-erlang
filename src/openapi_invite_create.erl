-module(openapi_invite_create).

-export([encode/1]).

-export_type([openapi_invite_create/0]).

-type openapi_invite_create() ::
    #{
        'email' := binary(),
        'role' := binary()
    }.

-spec encode(openapi_invite_create()) -> map().
encode(#{'email' := _, 'role' := _} = Value) ->
    maps:with(['email', 'role'], Value).
