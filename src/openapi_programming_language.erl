-module(openapi_programming_language).

-export([encode/1]).

-export_type([openapi_programming_language/0]).

-type openapi_programming_language() :: map().

-spec encode(map()) -> map().
encode(Value) when is_map(Value) -> Value.
