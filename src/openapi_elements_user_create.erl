-module(openapi_elements_user_create).

-export([encode/1]).

-export_type([openapi_elements_user_create/0]).

-type openapi_elements_user_create() ::
    #{
        'key' := binary(),
        'email' => binary(),
        'first_name' => binary(),
        'last_name' => binary(),
        'attributes' => map(),
        'role' => binary()
    }.

-spec encode(openapi_elements_user_create()) -> map().
encode(#{'key' := _} = Value) ->
    maps:with(['key', 'email', 'first_name', 'last_name', 'attributes', 'role'], Value).
