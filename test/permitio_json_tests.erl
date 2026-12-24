-module(permitio_json_tests).

-include_lib("eunit/include/eunit.hrl").

-define(RANDOM_INPUTS, 1000).
-define(REASONS, [
    cut_or_empty, not_json, text_after_the_value, repeated_name, too_deep, number_too_long
]).

reads_each_type_test_() ->
    [
        {Title, ?_assertEqual({ok, Json}, permitio_json:decode(Text))}
     || {Title, Text, Json} <- [
            {"null", ~"null", null},
            {"true", ~"true", true},
            {"false", ~"false", false},
            {"text", ~"\"alice\"", ~"alice"},
            {"empty text", ~"\"\"", ~""},
            {"integer", ~"12", 12},
            {"negative integer", ~"-12", -12},
            {"decimal", ~"1.5", 1.5},
            {"exponent", ~"[1E+5,-2e-1]", [1.0e5, -0.2]},
            {"empty list", ~"[]", []},
            {"list in its order", ~"[1,[2],3]", [1, [2], 3]},
            {"empty object", ~"{}", #{}},
            {"object", ~"{\"a\":{\"b\":[{}]},\"c\":null}", #{
                ~"a" => #{~"b" => [#{}]}, ~"c" => null
            }},
            {"space around", ~" \t\r\n{ \"a\" : 1 } \t\r\n", #{~"a" => 1}},
            {"escapes", ~B("\"\\\/\b\f\n\r\t\u00e9\u0000"), <<"\"\\/\b\f\n\r\t", "é"/utf8, 0>>},
            {"surrogate pair", ~B("\ud83d\ude00"), <<16#1F600/utf8>>}
        ]
    ].

refuses_what_is_not_one_whole_value_test_() ->
    [
        {Title, ?_assertEqual({error, Reason}, permitio_json:decode(Text))}
     || {Reason, Rows} <- [
            {cut_or_empty, [
                {"empty", ~""},
                {"only space", ~" \r\n"},
                {"cut object", ~"{\"allow\":true"},
                {"cut name", ~"{\"all"},
                {"cut word", ~"{\"allow\":t"},
                {"cut list", ~"[true"},
                {"cut number", ~"[1"},
                {"cut escape", ~B("\u00)},
                {"cut character", <<"\"", 16#C3>>}
            ]},
            {text_after_the_value, [
                {"second value", ~"{\"allow\":true}{\"allow\":false}"},
                {"second value on its own line", ~"{}\n{}"},
                {"bracket too many", ~"{}}"},
                {"zero byte", <<"{}", 0>>},
                {"space that JSON does not have", <<"{}", 11>>},
                {"zero in front of a number", ~"01"}
            ]},
            {not_json, [
                {"HTML", ~"<html></html>"},
                {"byte order mark", <<16#FEFF/utf8, "{}">>},
                {"comma at the end", ~"{\"a\":1,}"},
                {"name without quotes", ~"{a:1}"},
                {"single quotes", ~"{'a':1}"},
                {"NaN", ~"[NaN]"},
                {"word in capitals", ~"{\"allow\":True}"},
                {"number that is too large for a float", ~"[1e400]"},
                {"line break in a text", ~"\"a\nb\""},
                {"byte that is not UTF-8", <<"\"", 16#FF, "\"">>},
                {"character in a form that is too long", <<"\"", 16#C0, 16#80, "\"">>},
                {"half of a surrogate pair", ~B("\ud83d and more")}
            ]},
            {repeated_name, [
                {"name twice", ~"{\"allow\":true,\"allow\":false}"},
                {"name twice with the same value", ~"{\"allow\":true,\"allow\":true}"},
                {"name twice inside", ~"[{\"a\":{\"b\":1,\"c\":2,\"b\":3}}]"},
                {"name once with an escape", ~B({"allow":true,"\u0061llow":false})}
            ]}
        ],
        {Title, Text} <- Rows
    ].

the_same_name_in_two_objects_is_fine_test() ->
    ?assertEqual(
        {ok, #{~"a" => #{~"a" => 1}, ~"b" => [#{~"a" => 2}, #{~"a" => 3}]}},
        permitio_json:decode(~"{\"a\":{\"a\":1},\"b\":[{\"a\":2},{\"a\":3}]}")
    ).

reads_220_levels_and_no_more_test_() ->
    [
        {Title, fun() ->
            ?assertMatch({ok, _}, permitio_json:decode(nested(Open, Close, 220))),
            ?assertEqual({error, too_deep}, permitio_json:decode(nested(Open, Close, 221)))
        end}
     || {Title, Open, Close} <- [{"lists", ~"[", ~"]"}, {"objects", ~"{\"a\":", ~"}"}]
    ].

nested(Open, Close, Levels) ->
    <<(binary:copy(Open, Levels))/binary, "1", (binary:copy(Close, Levels))/binary>>.

levels_side_by_side_do_not_add_up_test() ->
    Text = iolist_to_binary(["[", lists:join(~",", lists:duplicate(500, ~"{\"a\":[]}")), "]"]),
    ?assertEqual({ok, lists:duplicate(500, #{~"a" => []})}, permitio_json:decode(Text)).

a_million_open_brackets_are_refused_test() ->
    ?assertEqual({error, too_deep}, permitio_json:decode(binary:copy(~"[", 1_000_000))).

integers_are_exact_test_() ->
    [
        {
            integer_to_list(Number),
            ?_assertEqual(
                {ok, [Number]}, permitio_json:decode(iolist_to_binary(json:encode([Number])))
            )
        }
     || Number <- [0, 1 bsl 53 + 1, -(1 bsl 63), 1 bsl 64 - 1, 123456789012345678901234567890]
    ].

reads_1000_digits_and_no_more_test_() ->
    [
        {Title, fun() ->
            Longest = <<Sign/binary, (binary:copy(~"9", 1000))/binary>>,
            ?assertEqual({ok, binary_to_integer(Longest)}, permitio_json:decode(Longest)),
            ?assertEqual({error, number_too_long}, permitio_json:decode(<<Longest/binary, "9">>))
        end}
     || {Title, Sign} <- [{"positive", ~""}, {"negative", ~"-"}]
    ].

a_text_does_not_keep_the_whole_reply_test() ->
    Long = binary:copy(~"x", 100),
    Reply = iolist_to_binary(
        json:encode(#{~"long" => Long, ~"rest" => binary:copy(~"y", 100_000)})
    ),
    {ok, #{~"long" := Text}} = permitio_json:decode(Reply),
    ?assertEqual(100, binary:referenced_byte_size(Text)).

writes_what_it_reads_test() ->
    Json = #{
        ~"text" => <<"é \" \\ \n"/utf8, 0>>,
        ~"list" => [null, true, false, 12, -1.5, [], #{}],
        ~"large" => 123456789012345678901234567890
    },
    ?assertEqual({ok, Json}, permitio_json:decode(written(Json))).

written(Json) ->
    iolist_to_binary(permitio_json:encode(Json)).

%% Random input. A failure shows the seed: rand:seed(exsss, Seed) gives the same input again.

random_values_come_back_test() ->
    Seed = seed(),
    repeat(fun() ->
        Json = value(4),
        ?assertEqual({ok, Json}, permitio_json:decode(written(Json)), Seed)
    end).

a_random_cut_is_refused_test() ->
    Seed = seed(),
    repeat(fun() ->
        Text = written([value(4)]),
        Cut = binary:part(Text, 0, rand:uniform(byte_size(Text)) - 1),
        ?assertEqual({error, cut_or_empty}, permitio_json:decode(Cut), {Seed, Text})
    end).

random_changes_never_raise_test() ->
    Seed = seed(),
    repeat(fun() ->
        Text = changed(written(value(4)), rand:uniform(3)),
        case permitio_json:decode(Text) of
            {ok, Json} ->
                ?assertEqual({ok, Json}, permitio_json:decode(written(Json)), {Seed, Text});
            {error, Reason} ->
                ?assert(lists:member(Reason, ?REASONS), {Seed, Text, Reason})
        end
    end).

seed() ->
    Seed = erlang:system_time(),
    _ = rand:seed(exsss, Seed),
    Seed.

repeat(Check) ->
    lists:foreach(fun(_) -> Check() end, lists:seq(1, ?RANDOM_INPUTS)).

changed(Text, 0) ->
    Text;
changed(Text, Times) ->
    At = rand:uniform(byte_size(Text) + 1) - 1,
    <<Before:At/binary, After/binary>> = Text,
    changed(change(rand:uniform(3), Before, After), Times - 1).

change(1, Before, <<_, After/binary>>) -> <<Before/binary, After/binary>>;
change(2, Before, <<_, After/binary>>) -> <<Before/binary, (random_byte()), After/binary>>;
change(_, Before, After) -> <<Before/binary, (random_byte()), After/binary>>.

random_byte() ->
    case rand:uniform(2) of
        1 -> binary:at(~B({}[]",:\0-1eE.tfn ), rand:uniform(18) - 1);
        2 -> rand:uniform(256) - 1
    end.

value(0) ->
    value_of(rand:uniform(5), 0);
value(Levels) ->
    value_of(rand:uniform(7), Levels - 1).

value_of(1, _) -> null;
value_of(2, _) -> rand:uniform(2) =:= 1;
value_of(3, _) -> rand:uniform(1 bsl 80) - 1 bsl 79;
value_of(4, _) -> (rand:uniform() - 0.5) * math:pow(10, rand:uniform(40) - 20);
value_of(5, _) -> text();
value_of(6, Levels) -> [value(Levels) || _ <- lists:seq(1, rand:uniform(5) - 1)];
value_of(7, Levels) -> #{text() => value(Levels) || _ <- lists:seq(1, rand:uniform(5) - 1)}.

text() ->
    <<<<(character(rand:uniform(4)))/utf8>> || _ <- lists:seq(1, rand:uniform(12) - 1)>>.

character(1) -> rand:uniform(128) - 1;
character(2) -> 16#7F + rand:uniform(16#700);
character(3) -> 16#E000 + rand:uniform(16#1FFF);
character(4) -> 16#FFFF + rand:uniform(16#100000).
