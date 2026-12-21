-module(openapi_role_data).

-export([encode/1]).

-export_type([openapi_role_data/0]).

-type openapi_role_data() ::
    #{'grants' => map()}.

-spec encode(openapi_role_data()) -> map().
encode(#{} = Value) ->
    maps:with(['grants'], Value).
