-module(openapi_paginated_result_opa_decision_log_).

-export([encode/1]).

-export_type([openapi_paginated_result_opa_decision_log_/0]).

-type openapi_paginated_result_opa_decision_log_() ::
    #{
        'data' := list(),
        'total_count' := integer(),
        'page_count' => integer()
    }.

-spec encode(openapi_paginated_result_opa_decision_log_()) -> map().
encode(#{'data' := _, 'total_count' := _} = Value) ->
    maps:with(['data', 'total_count', 'page_count'], Value).
