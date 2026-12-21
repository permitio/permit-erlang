-module(openapi_elements_env_type_read).

-export([encode/1]).

-export_type([openapi_elements_env_type_read/0]).

-type openapi_elements_env_type_read() ::
    #{
        'roles_to_levels' := map(),
        'elements_type' := binary()
    }.

-spec encode(openapi_elements_env_type_read()) -> map().
encode(#{'roles_to_levels' := _, 'elements_type' := _} = Value) ->
    maps:with(['roles_to_levels', 'elements_type'], Value).
