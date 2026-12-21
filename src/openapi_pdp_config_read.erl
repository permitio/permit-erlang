-module(openapi_pdp_config_read).

-export([encode/1]).

-export_type([openapi_pdp_config_read/0]).

-type openapi_pdp_config_read() ::
    #{
        'id' := binary(),
        'name' => binary(),
        'organization_id' := binary(),
        'project_id' := binary(),
        'environment_id' := binary(),
        'client_secret' := binary()
    }.

-spec encode(openapi_pdp_config_read()) -> map().
encode(
    #{
        'id' := _,
        'organization_id' := _,
        'project_id' := _,
        'environment_id' := _,
        'client_secret' := _
    } = Value
) ->
    maps:with(
        ['id', 'name', 'organization_id', 'project_id', 'environment_id', 'client_secret'],
        Value
    ).
