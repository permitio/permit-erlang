-module(openapi_environment_stats).

-export([encode/1]).

-export_type([openapi_environment_stats/0]).

-type openapi_environment_stats() ::
    #{
        'key' := binary(),
        'id' := binary(),
        'organization_id' := binary(),
        'project_id' := binary(),
        'created_at' := binary(),
        'updated_at' := binary(),
        'name' := binary(),
        'description' => binary(),
        'custom_branch_name' => binary(),
        'pdp_configs' := list(),
        'stats' := openapi_statistics:openapi_statistics()
    }.

-spec encode(openapi_environment_stats()) -> map().
encode(
    #{
        'key' := _,
        'id' := _,
        'organization_id' := _,
        'project_id' := _,
        'created_at' := _,
        'updated_at' := _,
        'name' := _,
        'pdp_configs' := _,
        'stats' := _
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
            'custom_branch_name',
            'pdp_configs',
            'stats'
        ],
        Value
    ).
