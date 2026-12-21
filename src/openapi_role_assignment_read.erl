-module(openapi_role_assignment_read).

-export([encode/1]).

-export_type([openapi_role_assignment_read/0]).

-type openapi_role_assignment_read() ::
    #{
        'id' := binary(),
        'user' := binary(),
        'role' := binary(),
        'tenant' := binary(),
        'user_id' := binary(),
        'role_id' := binary(),
        'tenant_id' := binary(),
        'organization_id' := binary(),
        'project_id' := binary(),
        'environment_id' := binary(),
        'created_at' := binary()
    }.

-spec encode(openapi_role_assignment_read()) -> map().
encode(
    #{
        'id' := _,
        'user' := _,
        'role' := _,
        'tenant' := _,
        'user_id' := _,
        'role_id' := _,
        'tenant_id' := _,
        'organization_id' := _,
        'project_id' := _,
        'environment_id' := _,
        'created_at' := _
    } = Value
) ->
    maps:with(
        [
            'id',
            'user',
            'role',
            'tenant',
            'user_id',
            'role_id',
            'tenant_id',
            'organization_id',
            'project_id',
            'environment_id',
            'created_at'
        ],
        Value
    ).
