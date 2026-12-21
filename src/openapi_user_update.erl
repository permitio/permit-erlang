-module(openapi_user_update).

-export([encode/1]).

-export_type([openapi_user_update/0]).

-type openapi_user_update() ::
    #{
        'email' => binary(),
        'first_name' => binary(),
        'last_name' => binary(),
        'attributes' => map()
    }.

-spec encode(openapi_user_update()) -> map().
encode(#{} = Value) ->
    maps:with(['email', 'first_name', 'last_name', 'attributes'], Value).
