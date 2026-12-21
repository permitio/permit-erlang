-module(openapi_user_create).

-export([encode/1]).

-export_type([openapi_user_create/0]).

-type openapi_user_create() ::
    #{
        'key' := binary(),
        'email' => binary(),
        'first_name' => binary(),
        'last_name' => binary(),
        'attributes' => map()
    }.

-spec encode(openapi_user_create()) -> map().
encode(#{'key' := _} = Value) ->
    maps:with(['key', 'email', 'first_name', 'last_name', 'attributes'], Value).
