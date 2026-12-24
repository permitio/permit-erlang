-module(permitio_hidden_tests).

-include_lib("eunit/include/eunit.hrl").

-define(SECRET, ~"a-text-that-nobody-may-see").

a_call_opens_a_hidden_value_test_() ->
    [
        ?_assertEqual(Value, (permitio_hidden:wrap(Value))())
     || Value <- [?SECRET, ~"", null, 12, [], #{~"a" => 1}]
    ].

no_print_shows_a_hidden_value_test_() ->
    Hidden = permitio_hidden:wrap(?SECRET),
    [
        {
            lists:flatten(io_lib:format("~s of ~s", [Format, Title])),
            ?_assertNot(shows_the_secret(io_lib:format(Format, [Term])))
        }
     || Format <- ["~p", "~tp", "~w", "~tw", "~0p"],
        {Title, Term} <- [
            {"the value", Hidden},
            {"a map", #{email => Hidden}},
            {"a list in a tuple", {error, [Hidden]}},
            {"a hidden map", permitio_hidden:wrap(#{email => ?SECRET})}
        ]
    ].

the_test_above_sees_a_value_that_is_not_hidden_test_() ->
    [
        ?_assert(shows_the_secret(io_lib:format(Format, [#{a => ?SECRET}])))
     || Format <- ["~p", "~w"]
    ].

%% ~w prints a binary as the numbers of its bytes.
shows_the_secret(Printed) ->
    Numbers = lists:join(",", [integer_to_list(Byte) || <<Byte>> <= ?SECRET]),
    lists:any(fun(Form) -> string:find(Printed, Form) =/= nomatch end, [?SECRET, Numbers]).

two_hidden_values_are_equal_if_their_values_are_test() ->
    ?assert(permitio_hidden:wrap(~"a") =:= permitio_hidden:wrap(~"a")),
    ?assertNot(permitio_hidden:wrap(~"a") =:= permitio_hidden:wrap(~"b")).

reveal_opens_hidden_values_at_every_depth_test_() ->
    Hidden = permitio_hidden:wrap(?SECRET),
    [
        {Title, ?_assertEqual(Opened, permitio_hidden:reveal(Term))}
     || {Title, Term, Opened} <- [
            {"the value itself", Hidden, ?SECRET},
            {"in a map", #{email => Hidden, key => ~"a"}, #{email => ?SECRET, key => ~"a"}},
            {"in a list", [1, Hidden], [1, ?SECRET]},
            {"in a list of maps", [#{a => [#{b => Hidden}]}], [#{a => [#{b => ?SECRET}]}]},
            {"in a hidden map", permitio_hidden:wrap(#{a => Hidden}), #{a => ?SECRET}},
            {"in a hidden list", permitio_hidden:wrap([Hidden]), [?SECRET]},
            {"a function of the caller", fun() -> [?SECRET] end, [?SECRET]}
        ]
    ].

reveal_leaves_everything_else_as_it_is_test_() ->
    Hidden = permitio_hidden:wrap(?SECRET),
    [
        {Title, ?_assertEqual(Term, permitio_hidden:reveal(Term))}
     || {Title, Term} <- [
            {"text", ~"a"},
            {"atom", null},
            {"number", 1.5},
            {"empty map", #{}},
            {"empty list", []},
            {"function with an argument", fun(Value) -> Value end},
            {"tuple", {basic, Hidden}},
            {"process", self()},
            {"name in a map", #{Hidden => 1}},
            {"improper list", [Hidden | ~"a"]}
        ]
    ].

reveal_opens_a_function_that_returns_a_function_once_test() ->
    Inner = permitio_hidden:wrap(?SECRET),
    ?assertEqual(Inner, permitio_hidden:reveal(permitio_hidden:wrap(Inner))).

an_exception_in_a_function_of_the_caller_is_not_caught_test() ->
    ?assertError(no_such_key, permitio_hidden:reveal(#{key => fun() -> error(no_such_key) end})).
