-module(openapi_action_block_read).

-export([encode/1]).

-export_type([openapi_action_block_read/0]).

-type openapi_action_block_read() ::
    #{
        'name' => binary(),
        'description' => binary(),
        'id' := binary(),
        'key' => binary()
    }.

-spec encode(openapi_action_block_read()) -> map().
encode(#{'id' := _} = Value) ->
    maps:with(['name', 'description', 'id', 'key'], Value).
