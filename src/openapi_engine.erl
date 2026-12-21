-module(openapi_engine).

-export([encode/1]).

-export_type([openapi_engine/0]).

-type openapi_engine() :: map().

-spec encode(map()) -> map().
encode(Value) when is_map(Value) -> Value.
