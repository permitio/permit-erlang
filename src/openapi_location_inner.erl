-module(openapi_location_inner).

-export([encode/1]).

-export_type([openapi_location_inner/0]).

-type openapi_location_inner() :: map().

-spec encode(map()) -> map().
encode(Value) when is_map(Value) -> Value.
