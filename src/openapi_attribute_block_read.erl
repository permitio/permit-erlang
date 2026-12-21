-module(openapi_attribute_block_read).

-export([encode/1]).

-export_type([openapi_attribute_block_read/0]).

-type openapi_attribute_block_read() ::
    #{
        'type' := openapi_attribute_type:openapi_attribute_type(),
        'description' => binary(),
        'id' := binary(),
        'key' => binary()
    }.

-spec encode(openapi_attribute_block_read()) -> map().
encode(#{'type' := _, 'id' := _} = Value) ->
    maps:with(['type', 'description', 'id', 'key'], Value).
