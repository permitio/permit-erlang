-module(openapi_language_instructions).

-export([encode/1]).

-export_type([openapi_language_instructions/0]).

-type openapi_language_instructions() ::
    #{
        'language' := openapi_programming_language:openapi_programming_language(),
        'label' := binary(),
        'instructions' := binary()
    }.

-spec encode(openapi_language_instructions()) -> map().
encode(#{'language' := _, 'label' := _, 'instructions' := _} = Value) ->
    maps:with(['language', 'label', 'instructions'], Value).
