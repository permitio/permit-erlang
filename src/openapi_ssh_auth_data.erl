-module(openapi_ssh_auth_data).

-export([encode/1]).

-export_type([openapi_ssh_auth_data/0]).

-type openapi_ssh_auth_data() ::
    #{
        'auth_type' => binary(),
        'username' := binary(),
        'public_key' => binary(),
        'private_key' := binary()
    }.

-spec encode(openapi_ssh_auth_data()) -> map().
encode(#{'username' := _, 'private_key' := _} = Value) ->
    maps:with(['auth_type', 'username', 'public_key', 'private_key'], Value).
