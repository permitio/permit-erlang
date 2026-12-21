-module(openapi_relationship_tuple_object).

-export([encode/1]).

-export_type([openapi_relationship_tuple_object/0]).

-type openapi_relationship_tuple_object() ::
    #{
        'subject_str' := binary(),
        'relation_str' := binary(),
        'object_str' := binary()
    }.

-spec encode(openapi_relationship_tuple_object()) -> map().
encode(#{'subject_str' := _, 'relation_str' := _, 'object_str' := _} = Value) ->
    maps:with(['subject_str', 'relation_str', 'object_str'], Value).
