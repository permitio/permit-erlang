-module(openapi_elements_config_update).

-export([encode/1]).

-export_type([openapi_elements_config_update/0]).

-type openapi_elements_config_update() ::
    #{
        'name' => binary(),
        'elements_type' => openapi_elements_type:openapi_elements_type(),
        'settings' => map(),
        'roles_to_levels' := map(),
        'webhook' => openapi_webhook_update:openapi_webhook_update()
    }.

-spec encode(openapi_elements_config_update()) -> map().
encode(#{'roles_to_levels' := _} = Value) ->
    maps:with(['name', 'elements_type', 'settings', 'roles_to_levels', 'webhook'], Value).
