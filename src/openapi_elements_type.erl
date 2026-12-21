-module(openapi_elements_type).

-export([encode/1]).

-export_type([openapi_elements_type/0]).

-type openapi_elements_type() :: binary().

-spec encode(binary()) -> binary().
encode(Value) when is_binary(Value) -> Value.
