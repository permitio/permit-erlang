-module(openapi_condition_set_rule_read).

-export([encode/1]).

-export_type([openapi_condition_set_rule_read/0]).

-type openapi_condition_set_rule_read() ::
    #{
        'id' := binary(),
        'key' := binary(),
        'user_set' := binary(),
        'permission' := binary(),
        'resource_set' := binary(),
        'organization_id' := binary(),
        'project_id' := binary(),
        'environment_id' := binary(),
        'created_at' := binary(),
        'updated_at' := binary()
    }.

-spec encode(openapi_condition_set_rule_read()) -> map().
encode(
    #{
        'id' := _,
        'key' := _,
        'user_set' := _,
        'permission' := _,
        'resource_set' := _,
        'organization_id' := _,
        'project_id' := _,
        'environment_id' := _,
        'created_at' := _,
        'updated_at' := _
    } = Value
) ->
    maps:with(
        [
            'id',
            'key',
            'user_set',
            'permission',
            'resource_set',
            'organization_id',
            'project_id',
            'environment_id',
            'created_at',
            'updated_at'
        ],
        Value
    ).
