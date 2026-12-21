-module(openapi_user_login_request_input).

-export([encode/1]).

-export_type([openapi_user_login_request_input/0]).

-type openapi_user_login_request_input() ::
    #{
        'user_id' := binary(),
        'tenant_id' := binary()
    }.

-spec encode(openapi_user_login_request_input()) -> map().
encode(#{'user_id' := _, 'tenant_id' := _} = Value) ->
    maps:with(['user_id', 'tenant_id'], Value).
