-module(openapi_invite_attempt_result).

-export([encode/1]).

-export_type([openapi_invite_attempt_result/0]).

-type openapi_invite_attempt_result() ::
    #{
        'invite_successful' => boolean(),
        'invite_failed_reason' => binary()
    }.

-spec encode(openapi_invite_attempt_result()) -> map().
encode(#{} = Value) ->
    maps:with(['invite_successful', 'invite_failed_reason'], Value).
