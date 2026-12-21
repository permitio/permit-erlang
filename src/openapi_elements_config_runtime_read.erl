-module(openapi_elements_config_runtime_read).

-export([encode/1]).

-export_type([openapi_elements_config_runtime_read/0]).

-type permission_level() :: openapi_elements_permission_level:openapi_elements_permission_level().

-type openapi_elements_config_runtime_read() ::
    #{
        'config' := openapi_elements_config_read:openapi_elements_config_read(),
        'current_permission_level' := permission_level()
    }.

-spec encode(openapi_elements_config_runtime_read()) -> map().
encode(#{'config' := _, 'current_permission_level' := _} = Value) ->
    maps:with(['config', 'current_permission_level'], Value).
