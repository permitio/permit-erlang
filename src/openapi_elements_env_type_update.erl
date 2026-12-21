-module(openapi_elements_env_type_update).

-export([encode/1]).

-export_type([openapi_elements_env_type_update/0]).

-type openapi_elements_env_type_update() ::
    #{'roles_to_levels' => map()}.

-spec encode(openapi_elements_env_type_update()) -> map().
encode(#{} = Value) ->
    maps:with(['roles_to_levels'], Value).
