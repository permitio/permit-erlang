-module(openapi_login_result).

-export([encode/1]).

-export_type([openapi_login_result/0]).

-type openapi_login_result() ::
    #{
        'logged_in' := boolean(),
        'expires_at' := integer(),
        'active_org_id' => binary(),
        'invite_attempt' => openapi_invite_attempt_result:openapi_invite_attempt_result()
    }.

-spec encode(openapi_login_result()) -> map().
encode(#{'logged_in' := _, 'expires_at' := _} = Value) ->
    maps:with(['logged_in', 'expires_at', 'active_org_id', 'invite_attempt'], Value).
