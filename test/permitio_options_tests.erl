-module(permitio_options_tests).

-include_lib("eunit/include/eunit.hrl").

-define(RANDOM_INPUTS, 1000).
-define(NOT_TEXT, "must be text as a binary, such as ~\"alice\"").
-define(NOT_A_TIME, "must be a time such as 2026-01-02T03:04:05Z, or seconds").
-define(NOT_A_WAIT, "must be a number of milliseconds from 0 to 60000").
-define(TIME, ~"2026-01-02T03:04:05Z").
-define(SECONDS, 1767323045).

%%% The table

keeps_the_order_of_the_table_test() ->
    Table = [{search, text}, {role, texts}, {page, count}],
    ?assertEqual(
        {[{~"search", ~"a"}, {~"role", ~"y"}, {~"role", ~"x"}, {~"page", ~"2"}], 0},
        permitio_options:query(Table, #{page => 2, role => [~"y", ~"x"], search => ~"a"})
    ).

leaves_out_what_is_not_given_test() ->
    ?assertEqual({[], 0}, permitio_options:query([{search, text}, {page, count}], #{})).

refuses_an_option_that_is_not_in_the_table_test_() ->
    [
        {Title, ?_assertThrow({invalid_argument, Text}, query([{group, text}], Options))}
     || {Title, Options, Text} <- [
            {"misspelled", #{groups => ~"a"}, ~"the options have no groups"},
            {"next to a known one", #{group => ~"a", role => ~"b"}, ~"the options have no role"},
            {"name as a text", #{~"group" => ~"a"},
                ~"the options need the atom group as a key, not a text"},
            {"other text", #{~"private" => ~"a"}, ~"the options have no key that is not an atom"},
            {"other term", #{{private, 1} => ~"a"}, ~"the options have no key that is not an atom"}
        ]
    ].

refuses_options_that_are_no_map_test_() ->
    [
        ?_assertThrow({invalid_argument, ~"the options must be a map"}, query([], Options))
     || Options <- [[], [{group, ~"a"}], null, undefined, ~"a"]
    ].

opens_hidden_values_test() ->
    Hidden = permitio_hidden:wrap(~"alice"),
    ?assertEqual(
        [{~"user", ~"alice"}, {~"role", ~"alice"}],
        query([{user, text}, {role, texts}], #{user => Hidden, role => [Hidden]})
    ).

%%% One value

writes_each_kind_test_() ->
    [
        {Title, ?_assertEqual([{~"a", Text} || Text <- Sent], query([{a, Kind}], #{a => Value}))}
     || {Title, Kind, Value, Sent} <- [
            {"text", text, ~"é&", [~"é&"]},
            {"any text", any_text, ~"b", [~"b"]},
            {"blank text", any_text, ~"", [~""]},
            {"one of several texts", texts, ~"b", [~"b"]},
            {"several texts", texts, [~"b", ~"c", ~"b"], [~"b", ~"c", ~"b"]},
            {"several blank texts", any_texts, [~"", ~" "], [~"", ~" "]},
            {"one blank text", any_texts, ~"", [~""]},
            {"flag that is on", flag, true, [~"true"]},
            {"flag that is off", flag, false, []},
            {"boolean true", boolean, true, [~"true"]},
            {"boolean false", boolean, false, [~"false"]},
            {"smallest count", count, 1, [~"1"]},
            {"large count", count, 1 bsl 70, [~"1180591620717411303424"]}
        ]
    ].

refuses_a_value_of_another_type_test_() ->
    [
        {Title, ?_assertThrow({invalid_argument, Text}, query([{a, Kind}], #{a => Value}))}
     || {Title, Kind, Value, Text} <- [
            {"string", text, "alice", <<"a ", ?NOT_TEXT>>},
            {"atom", any_text, alice, <<"a ", ?NOT_TEXT>>},
            {"text that is not UTF-8", text, <<255>>, ~"a is not valid UTF-8"},
            {"blank text", text, ~" ", ~"a is blank"},
            {"blank text in a list", texts, [~"b", ~""], ~"a is blank"},
            {"string in place of a list", texts, "alice", <<"a ", ?NOT_TEXT>>},
            {"improper list", texts, [~"b" | ~"c"], <<"a ", ?NOT_TEXT>>},
            {"map in place of a list", any_texts, #{}, <<"a ", ?NOT_TEXT>>},
            {"text for a flag", flag, ~"true", ~"a must be true or false"},
            {"number for a boolean", boolean, 1, ~"a must be true or false"},
            {"zero", count, 0, ~"a must be an integer from 1"},
            {"float", count, 2.0, ~"a must be an integer from 1"},
            {"text for a count", count, ~"2", ~"a must be an integer from 1"}
        ]
    ].

%% A lookup that found nothing must not become a request for everything.
refuses_a_filter_without_a_value_test_() ->
    [
        {
            lists:flatten(io_lib:format("~p for ~p", [Value, Kind])),
            ?_assertThrow({invalid_argument, _}, query([{a, Kind}], #{a => Value}))
        }
     || Kind <- [
            text,
            any_text,
            texts,
            any_texts,
            flag,
            boolean,
            count,
            time_from,
            time_to,
            attributes,
            wait,
            wait_not_zero,
            {always, ~"b", ~"c"}
        ],
        Value <- [null, undefined, nil, []]
    ].

says_what_to_do_without_a_value_test_() ->
    [
        ?_assertThrow({invalid_argument, Text}, query([{a, Kind}], #{a => Value}))
     || {Kind, Value, Text} <- [
            {text, null, ~"a is not set. Leave it out"},
            {any_texts, undefined, ~"a is not set. Leave it out"},
            {count, nil, ~"a is not set. Leave it out"},
            {time_from, null, ~"a is not set. Leave it out"},
            {attributes, null, ~"a is not set. Leave it out"},
            {{always, ~"b", ~"c"}, null, ~"a is not set. Leave it out"},
            {texts, [], ~"a is empty. Leave it out, or name at least one"},
            {any_texts, [], ~"a is empty. Leave it out, or name at least one"},
            {attributes, #{}, ~"a must be a map with at least one attribute"}
        ]
    ].

a_parameter_that_is_always_sent_has_a_default_test() ->
    Table = [{missing_users, {always, ~"missing_user_policy", ~"fail"}}],
    ?assertEqual([{~"missing_user_policy", ~"fail"}], query(Table, #{})),
    ?assertEqual(
        [{~"missing_user_policy", ~"create"}], query(Table, #{missing_users => ~"create"})
    ).

%%% Times

writes_a_time_in_seconds_that_include_it_test_() ->
    [
        {Title, fun() ->
            ?assertEqual([{~"a", From}], query([{a, time_from}], #{a => Time})),
            ?assertEqual([{~"a", To}], query([{a, time_to}], #{a => Time}))
        end}
     || {Title, Time, From, To} <- [
            {"seconds", ?SECONDS, ~"1767323045", ~"1767323045"},
            {"UTC", ?TIME, ~"1767323045", ~"1767323045"},
            {"small letters", ~"2026-01-02t03:04:05z", ~"1767323045", ~"1767323045"},
            {"space in the middle", ~"2026-01-02 03:04:05+00:00", ~"1767323045", ~"1767323045"},
            {"zone to the east", ~"2026-01-02T05:34:05+02:30", ~"1767323045", ~"1767323045"},
            {"zone to the west", ~"2026-01-01T22:04:05-05:00", ~"1767323045", ~"1767323045"},
            {"part of a second", ~"2026-01-02T03:04:05.000001Z", ~"1767323045", ~"1767323046"},
            {"nearly the next one", ~"2026-01-02T03:04:05.999999Z", ~"1767323045", ~"1767323046"},
            {"day of a leap year", ~"2028-02-29T00:00:00Z", ~"1835395200", ~"1835395200"},
            %% The API ignores both times if one of them is 0.
            {"start of 1970", 0, ~"1", ~"1"},
            {"before 1970", ~"1969-12-31T23:59:59.5Z", ~"1", ~"1"},
            {"negative seconds", -5, ~"1", ~"1"},
            {"start of the year 0 in the east", ~"0000-01-01T00:00:00+02:00", ~"1", ~"1"},
            {"end of the year 9999", ~"9999-12-31T23:59:59Z", ~"253402300799", ~"253402300799"},
            {"end of the year 9999 in the west", ~"9999-12-31T23:59:59.5-05:00", ~"253402318799",
                ~"253402318800"}
        ]
    ].

refuses_what_is_no_time_test_() ->
    [
        {Title, fun() ->
            Text = <<"a ", ?NOT_A_TIME>>,
            ?assertThrow({invalid_argument, Text}, query([{a, time_from}], #{a => Time})),
            ?assertThrow({invalid_argument, Text}, query([{a, time_to}], #{a => Time}))
        end}
     || {Title, Time} <- [
            {"empty", ~""},
            {"date alone", ~"2026-01-02"},
            {"no zone", ~"2026-01-02T03:04:05"},
            {"day that the month does not have", ~"2026-02-30T03:04:05Z"},
            {"day of a leap year", ~"2026-02-29T03:04:05Z"},
            {"month 13", ~"2026-13-02T03:04:05Z"},
            {"hour 24", ~"2026-01-02T24:00:00Z"},
            {"minute 60", ~"2026-01-02T03:60:05Z"},
            {"second 60", ~"2026-01-02T03:04:60Z"},
            {"zone of more than a day", ~"2026-01-02T03:04:05+25:00"},
            {"zone without minutes", ~"2026-01-02T03:04:05+02"},
            {"ten digits behind the point", ~"2026-01-02T03:04:05.1234567891Z"},
            {"dot without digits", ~"2026-01-02T03:04:05.Z"},
            {"two fractions", ~"2026-01-02T03:04:05.1.2Z"},
            {"sign in the year", ~"+026-01-02T03:04:05Z"},
            {"line break at the end", ~"2026-01-02T03:04:05Z\n"},
            {"digits of another script", <<"2026-01-02T03:04:0", 16#665/utf8, "Z">>},
            {"words", ~"yesterday"}
        ]
    ].

refuses_a_time_of_another_type_test_() ->
    [
        ?_assertThrow(
            {invalid_argument, <<"a ", ?NOT_TEXT>>}, query([{a, time_from}], #{a => Time})
        )
     || Time <- [1767323045.0, "2026-01-02T03:04:05Z", {{2026, 1, 2}, {3, 4, 5}}, today]
    ].

times_can_be_compared_test() ->
    Nanoseconds = fun(Time) -> permitio_options:nanoseconds(Time, ~"a") end,
    ?assertEqual(?SECONDS * 1_000_000_000, Nanoseconds(?SECONDS)),
    ?assertEqual(Nanoseconds(?SECONDS), Nanoseconds(?TIME)),
    ?assertEqual(Nanoseconds(?TIME) + 1000, Nanoseconds(~"2026-01-02T03:04:05.000001Z")),
    ?assertEqual(Nanoseconds(?TIME) + 1, Nanoseconds(~"2026-01-02T03:04:05.000000001Z")),
    ?assertEqual(-1_750_000_000, Nanoseconds(~"1969-12-31T23:59:58.25Z")).

%%% Attributes

writes_an_attribute_as_the_api_stores_it_test_() ->
    [
        {Title, ?_assertEqual([{~"attr_a", Text}], attributes(#{a => Value}))}
     || {Title, Value, Text} <- [
            {"text", ~"Gold & more", ~"Gold & more"},
            {"empty text", ~"", ~""},
            {"true", true, ~"true"},
            {"false", false, ~"false"},
            {"integer", 10, ~"10"},
            {"negative integer", -3, ~"-3"},
            {"integer over 64 bits", 1 bsl 64, ~"18446744073709551616"},
            {"whole decimal", 10.0, ~"10.0"},
            {"zero", 0.0, ~"0.0"},
            {"negative zero", -0.0, ~"0.0"},
            {"decimal", 0.5, ~"0.5"},
            {"shortest digits", 0.1, ~"0.1"},
            {"all digits", 0.1 + 0.2, ~"0.30000000000000004"},
            {"negative decimal", -123.456, ~"-123.456"},
            {"small", -1.5e-7, ~"-0.00000015"},
            {"very small", 2.0e-44, ~"0.00000000000000000000000000000000000000000002"},
            {"large", 1.0e7, ~"10000000.0"},
            {"large with a fraction", 12345678.5, ~"12345678.5"},
            {"exponent and more digits", 1.234567e9, ~"1234567000.0"},
            {"largest with a fraction", 1.0e15, ~"1000000000000000.0"},
            {"just below the limit", 9999999999999998.0, ~"9999999999999998.0"},
            {"first without a fraction", 1.0e16, ~"10000000000000000"},
            {"larger", 1.5e19, ~"15000000000000000000"}
        ]
    ].

a_random_decimal_comes_back_without_an_exponent_test() ->
    Seed = erlang:system_time(),
    _ = rand:seed(exsss, Seed),
    [is_the_same_number(random_decimal(), Seed) || _ <- lists:seq(1, ?RANDOM_INPUTS)],
    ok.

is_the_same_number(Value, Seed) ->
    [{_, Text}] = attributes(#{a => Value}),
    ?assertEqual(match, re:run(Text, ~"^-?[0-9]+(\\.[0-9]+)?$", [{capture, none}]), {Seed, Value}),
    Fraction =
        case binary:match(Text, ~".") of
            nomatch -> ~".0";
            _ -> ~""
        end,
    ?assertEqual(Value, binary_to_float(<<Text/binary, Fraction/binary>>), Seed).

random_decimal() ->
    (rand:uniform() - 0.5) * math:pow(10, rand:uniform(80) - 40).

takes_a_name_as_an_atom_or_a_text_test() ->
    ?assertEqual(
        [{~"attr_a", ~"1"}, {~"attr_b c/é", ~"2"}],
        attributes(#{~"b c/é" => 2, a => 1})
    ).

refuses_other_attributes_test_() ->
    [
        {Title, ?_assertThrow({invalid_argument, Text}, attributes(Attributes))}
     || {Title, Attributes, Text} <- [
            {"list", [{a, 1}], ~"attributes must be a map with at least one attribute"},
            {"blank name", #{~" " => 1}, ~"attributes is blank"},
            {"name twice", #{a => 1, ~"a" => 2},
                ~"attributes has one name as an atom and as a text"},
            {"number as a name", #{1 => 1},
                ~"attributes has a name that is neither an atom nor a text"},
            {"null", #{a => null}, ~"attributes has a value that is no text, number or boolean"},
            {"list as a value", #{a => [~"gold"]},
                ~"attributes has a value that is no text, number or boolean"},
            {"map as a value", #{a => #{}},
                ~"attributes has a value that is no text, number or boolean"},
            {"string as a value", #{a => "gold"},
                ~"attributes has a value that is no text, number or boolean"},
            {"value that is not UTF-8", #{a => <<255>>}, ~"attributes is not valid UTF-8"}
        ]
    ].

%%% Waits

a_wait_is_sent_in_seconds_and_added_to_the_time_limit_test_() ->
    [
        {Title,
            ?_assertEqual(
                {[{~"wait", Text} || Text <- Sent], Wait},
                permitio_options:query([{wait, Kind}], #{wait => Wait})
            )}
     || {Title, Kind, Wait, Sent} <- [
            {"none", wait, 0, [~"0"]},
            {"longest", wait, 60000, [~"60"]},
            {"part of a second", wait, 1500, [~"1.5"]},
            {"none that is not sent", wait_not_zero, 0, []},
            {"shortest", wait_not_zero, 1, [~"0.001"]}
        ]
    ].

refuses_another_wait_test_() ->
    [
        ?_assertThrow(
            {invalid_argument, <<"wait ", ?NOT_A_WAIT>>}, query([{wait, Kind}], #{wait => Wait})
        )
     || Kind <- [wait, wait_not_zero], Wait <- [-1, 60001, 1.5, ~"5", infinity]
    ].

writes_seconds_test_() ->
    [
        ?_assertEqual(Text, permitio_options:seconds(Milliseconds))
     || {Milliseconds, Text} <- [
            {0, ~"0"},
            {5, ~"0.005"},
            {50, ~"0.05"},
            {500, ~"0.5"},
            {1000, ~"1"},
            {10010, ~"10.01"},
            {2592000000, ~"2592000"}
        ]
    ].

attributes(Attributes) ->
    query([{attributes, attributes}], #{attributes => Attributes}).

query(Table, Options) ->
    {Parameters, _} = permitio_options:query(Table, Options),
    Parameters.
