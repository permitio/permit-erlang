-module(permitio_replies_tests).
-moduledoc false.
-include_lib("eunit/include/eunit.hrl").

-define(CHECKS, [
    ~"permit.check",
    ~"permit.bulkCheck",
    ~"permit.filterObjects",
    ~"permit.checkUrl",
    ~"authZen.evaluation",
    ~"authZen.evaluations"
]).

%% The request of a wire case, to the API or to the PDP, gets the reply of its own operation.
answers_each_operation_test_() ->
    Plan = permitio_replies:plan(),
    Cases = cases(),
    Replies = #{Do => Case || #{~"id" := Id, ~"do" := Do} = Case <- Cases, ends(Id, ~"/all")},
    [
        {Id, ?_assertEqual(expected(map_get(Do, Replies)), Plan(request(Request)))}
     || #{~"id" := Id, ~"do" := Do, ~"request" := Request} <- Cases,
        ends(Id, ~"/all") orelse ends(Id, ~"/pdp"),
        not lists:member(Do, ?CHECKS)
    ].

allows_every_check_test_() ->
    [
        {Path, ?_assertEqual({reply, 200, Reply}, answer(~"POST", Path, Body))}
     || {Path, Body, Reply} <- [
            {~"/allowed", #{}, #{allow => true}},
            {~"/allowed_url", #{}, #{allow => true}},
            {~"/allowed/bulk", [#{}, #{}], #{allow => [#{allow => true}, #{allow => true}]}},
            {~"/access/v1/evaluation", #{}, #{decision => true}},
            {~"/access/v1/evaluations", #{evaluations => [#{}, #{}]}, #{
                evaluations => [#{decision => true}, #{decision => true}]
            }}
        ]
    ].

knows_no_other_request_test_() ->
    [
        ?_assertMatch({reply, 404, #{message := _}}, answer(Method, Path, #{}))
     || {Method, Path} <- [
            {~"PUT", ~"/allowed"},
            {~"GET", ~"/v2/facts/p/e/users/"},
            {~"GET", ~"/v2/facts/p/e/users/ann/more"},
            {~"GET", ~"/v2/facts"}
        ]
    ].

%% Such code would hide a mistake in the call.
finds_an_error_that_the_code_handles_test_() ->
    [
        {Title, fun() ->
            permitio_fixture:run(Plan, fun(Client, _) ->
                Code = fun() ->
                    case permitio:check(Client, ~"alice", ~"read", Resource) of
                        {ok, IsAllowed} -> IsAllowed;
                        {error, #{}} -> false
                    end
                end,
                ?assertError({errors_of_the_sdk, 1}, permitio_replies:without_errors(Code))
            end)
        end}
     || {Title, Plan, Resource} <- [
            {"a refused call", [], #{typ => ~"document"}},
            {"a reply with an error", [{reply, 403, #{}}], ~"document"}
        ]
    ].

gives_the_result_of_code_without_an_error_test() ->
    ?assertEqual(done, permitio_replies:without_errors(fun() -> done end)).

cases() ->
    lists:append([
        begin
            {ok, Text} = file:read_file(File),
            map_get(~"cases", json:decode(Text))
        end
     || File <- filelib:wildcard("api-specs/conformance/*.json")
    ]).

ends(Text, End) ->
    binary:longest_common_suffix([Text, End]) =:= byte_size(End).

request(#{~"method" := Method, ~"target" := Target} = Request) ->
    Body = iolist_to_binary(json:encode(maps:get(~"body", Request, null))),
    #{method => Method, target => Target, body => Body}.

answer(Method, Path, Body) ->
    (permitio_replies:plan())(request(#{~"method" => Method, ~"target" => Path, ~"body" => Body})).

expected(#{~"reply" := #{~"status" := Status, ~"body" := Body}}) -> {reply, Status, numbers(Body)};
expected(#{~"reply" := #{~"status" := Status}}) -> {reply, Status, [], ~""}.

numbers(#{~"$int" := Digits}) -> binary_to_integer(Digits);
numbers(#{} = Map) -> maps:map(fun(_, Value) -> numbers(Value) end, Map);
numbers(List) when is_list(List) -> lists:map(fun numbers/1, List);
numbers(Value) -> Value.
