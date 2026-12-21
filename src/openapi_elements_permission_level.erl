-module(openapi_elements_permission_level).

-export([encode/1]).

-export_type([openapi_elements_permission_level/0]).

-type openapi_elements_permission_level() :: map().

-spec encode(map()) -> map().
encode(Value) when is_map(Value) -> Value.
