-module(openapi_opa_metrics).

-export([encode/1]).

-export_type([openapi_opa_metrics/0]).

-type openapi_opa_metrics() ::
    #{
        'timer_rego_input_parse_ns' => integer(),
        'timer_rego_query_parse_ns' => integer(),
        'timer_rego_query_compile_ns' => integer(),
        'timer_rego_query_eval_ns' => integer(),
        'timer_rego_module_parse_ns' => integer(),
        'timer_rego_module_compile_ns' => integer(),
        'timer_server_handler_ns' => integer()
    }.

-spec encode(openapi_opa_metrics()) -> map().
encode(#{} = Value) ->
    maps:with(
        [
            'timer_rego_input_parse_ns',
            'timer_rego_query_parse_ns',
            'timer_rego_query_compile_ns',
            'timer_rego_query_eval_ns',
            'timer_rego_module_parse_ns',
            'timer_rego_module_compile_ns',
            'timer_server_handler_ns'
        ],
        Value
    ).
