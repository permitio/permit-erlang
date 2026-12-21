-module(openapi_resource_id).

-export([encode/1]).

-export_type([openapi_resource_id/0]).

-type openapi_resource_id() :: map().

-spec encode(map()) -> map().
encode(Value) when is_map(Value) -> Value.
