-module(openapi_member_access_level).

-export([encode/1]).

-export_type([openapi_member_access_level/0]).

-type openapi_member_access_level() :: map().

-spec encode(map()) -> map().
encode(Value) when is_map(Value) -> Value.
