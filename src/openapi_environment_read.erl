-module(openapi_environment_read).

-export([encode/1]).

-export_type([openapi_environment_read/0]).

-type openapi_environment_read() ::
    #{
        'key' := binary(),
        'id' := binary(),
        'organization_id' := binary(),
        'project_id' := binary(),
        'created_at' := binary(),
        'updated_at' := binary(),
        'name' := binary(),
        'description' => binary(),
        'custom_branch_name' => binary()
    }.

-spec encode(openapi_environment_read()) -> map().
encode(
    #{
        'key' := _,
        'id' := _,
        'organization_id' := _,
        'project_id' := _,
        'created_at' := _,
        'updated_at' := _,
        'name' := _
    } = Value
) ->
    maps:with(
        [
            'key',
            'id',
            'organization_id',
            'project_id',
            'created_at',
            'updated_at',
            'name',
            'description',
            'custom_branch_name'
        ],
        Value
    ).
