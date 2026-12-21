-module(openapi_user_read).

-export([encode/1]).

-export_type([openapi_user_read/0]).

-type openapi_user_read() ::
    #{
        'key' := binary(),
        'id' := binary(),
        'organization_id' := binary(),
        'project_id' := binary(),
        'environment_id' := binary(),
        'roles' => list(),
        'email' => binary(),
        'first_name' => binary(),
        'last_name' => binary(),
        'attributes' => map()
    }.

-spec encode(openapi_user_read()) -> map().
encode(
    #{'key' := _, 'id' := _, 'organization_id' := _, 'project_id' := _, 'environment_id' := _} =
        Value
) ->
    maps:with(
        [
            'key',
            'id',
            'organization_id',
            'project_id',
            'environment_id',
            'roles',
            'email',
            'first_name',
            'last_name',
            'attributes'
        ],
        Value
    ).
