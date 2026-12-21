-module(openapi_embedded_login_request_output).

-export([encode/1]).

-export_type([openapi_embedded_login_request_output/0]).

-type openapi_embedded_login_request_output() ::
    #{
        'error' => binary(),
        'error_code' => integer(),
        'token' => binary(),
        'extra' => binary(),
        'redirect_url' := binary()
    }.

-spec encode(openapi_embedded_login_request_output()) -> map().
encode(#{'redirect_url' := _} = Value) ->
    maps:with(['error', 'error_code', 'token', 'extra', 'redirect_url'], Value).
