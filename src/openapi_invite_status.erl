-module(openapi_invite_status).

-export([encode/1]).

-export_type([openapi_invite_status/0]).

-type openapi_invite_status() :: map().

-spec encode(map()) -> map().
encode(Value) when is_map(Value) -> Value.
