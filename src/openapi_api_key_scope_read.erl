-module(openapi_api_key_scope_read).

-export([encode/1]).

-export_type([openapi_api_key_scope_read/0]).

-type openapi_api_key_scope_read() ::
    #{
        'organization_id' := binary(),
        'project_id' => binary(),
        'environment_id' => binary()
    }.

-spec encode(openapi_api_key_scope_read()) -> map().
encode(#{'organization_id' := _} = Value) ->
    maps:with(['organization_id', 'project_id', 'environment_id'], Value).
