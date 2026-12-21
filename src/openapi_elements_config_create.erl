-module(openapi_elements_config_create).

-export([encode/1]).

-export_type([openapi_elements_config_create/0]).

-type openapi_elements_config_create() ::
    #{
        'key' := binary(),
        'name' := binary(),
        'elements_type' := openapi_elements_type:openapi_elements_type(),
        'settings' := map(),
        'roles_to_levels' := map(),
        'webhook' => openapi_webhook_create:openapi_webhook_create()
    }.

-spec encode(openapi_elements_config_create()) -> map().
encode(
    #{'key' := _, 'name' := _, 'elements_type' := _, 'settings' := _, 'roles_to_levels' := _} =
        Value
) ->
    maps:with(
        ['key', 'name', 'elements_type', 'settings', 'roles_to_levels', 'webhook'], Value
    ).
