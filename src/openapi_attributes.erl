-module(openapi_attributes).

-export([encode/1]).

-export_type([openapi_attributes/0]).

-type openapi_attributes() :: map().

-spec encode(map()) -> map().
encode(Value) when is_map(Value) -> Value.
