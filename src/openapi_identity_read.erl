-module(openapi_identity_read).

-export([encode/1]).

-export_type([openapi_identity_read/0]).

-type openapi_identity_read() ::
    #{
        'user_id' := binary(),
        'provider' := binary(),
        'sub' := binary(),
        'email' := binary(),
        'email_verified' := boolean(),
        'auth0_info' := map()
    }.

-spec encode(openapi_identity_read()) -> map().
encode(
    #{
        'user_id' := _,
        'provider' := _,
        'sub' := _,
        'email' := _,
        'email_verified' := _,
        'auth0_info' := _
    } = Value
) ->
    maps:with(['user_id', 'provider', 'sub', 'email', 'email_verified', 'auth0_info'], Value).
