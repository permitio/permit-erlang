-module(openapi_data_source_entry).

-export([encode/1]).

-export_type([openapi_data_source_entry/0]).

-type openapi_data_source_entry() ::
    #{
        'url' := binary(),
        'config' => map(),
        'topics' => list(),
        'dst_path' => binary(),
        'save_method' => binary()
    }.

-spec encode(openapi_data_source_entry()) -> map().
encode(#{'url' := _} = Value) ->
    maps:with(['url', 'config', 'topics', 'dst_path', 'save_method'], Value).
