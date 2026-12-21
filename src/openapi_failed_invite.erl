-module(openapi_failed_invite).

-export([encode/1]).

-export_type([openapi_failed_invite/0]).

-type openapi_failed_invite() ::
    #{
        'email' := binary(),
        'reason' := binary()
    }.

-spec encode(openapi_failed_invite()) -> map().
encode(#{'email' := _, 'reason' := _} = Value) ->
    maps:with(['email', 'reason'], Value).
