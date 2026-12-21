-module(openapi_paginated_result_elements_config_read_).

-export([encode/1]).

-export_type([openapi_paginated_result_elements_config_read_/0]).

-type openapi_paginated_result_elements_config_read_() ::
    #{
        'data' := list(),
        'total_count' := integer(),
        'page_count' => integer()
    }.

-spec encode(openapi_paginated_result_elements_config_read_()) -> map().
encode(#{'data' := _, 'total_count' := _} = Value) ->
    maps:with(['data', 'total_count', 'page_count'], Value).
