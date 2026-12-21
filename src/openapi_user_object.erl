-module(openapi_user_object).

-export([encode/1]).

-export_type([openapi_user_object/0]).

-type openapi_user_object() ::
    #{
        'id' := binary(),
        'key' := binary(),
        'email' => binary(),
        'first_name' => binary(),
        'last_name' => binary(),
        'attributes' => map(),
        'assigned_roles' => list(),
        'created_at' := binary(),
        'updated_at' := binary()
    }.

-spec encode(openapi_user_object()) -> map().
encode(#{'id' := _, 'key' := _, 'created_at' := _, 'updated_at' := _} = Value) ->
    maps:with(
        [
            'id',
            'key',
            'email',
            'first_name',
            'last_name',
            'attributes',
            'assigned_roles',
            'created_at',
            'updated_at'
        ],
        Value
    ).
