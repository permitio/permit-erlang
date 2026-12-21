-module(openapi_data_source_config).

-export([encode/1]).

-export_type([openapi_data_source_config/0]).

-type openapi_data_source_config() ::
    #{'entries' := list()}.

-spec encode(openapi_data_source_config()) -> map().
encode(#{'entries' := _} = Value) ->
    maps:with(['entries'], Value).
