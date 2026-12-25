-module(permitio_redact_tests).

-include_lib("eunit/include/eunit.hrl").

-define(RANDOM_INPUTS, 1000).
-define(KEY, "canary-canary-canary").
-define(MARK, ~"[REDACTED]").

%%% Texts

replaces_credentials_test_() ->
    [
        {Text, fun() ->
            ?assertEqual(Clean, text(Text)),
            ?assertEqual(Clean, text(Clean))
        end}
     || {Text, Clean} <- [
            {~"bad key canary-canary-canary!", ~"bad key [REDACTED]!"},
            {~"another permit_key_AbC-1_2 here", ~"another [REDACTED] here"},
            {~"Authorization: Bearer abc.def then", ~"Authorization: [REDACTED] then"},
            {~"Authorization:Bearer  abc.def", ~"Authorization:[REDACTED]"},
            {~"authorization=abc then", ~"authorization=[REDACTED] then"},
            {~"Authorization: Basic dXNlcjpwYXNz then", ~"Authorization: [REDACTED] then"},
            {~B({"authorization": ["Basic dXNlcjpwYXNz"]}), ~B({"authorization": ["[REDACTED]"]})},
            {~"{'authorization': 'Basic dXNlcjpwYXNz'}", ~"{'authorization': '[REDACTED]'}"},
            {~"Authorization: Token abc.def then", ~"Authorization: [REDACTED] then"},
            {~"Authorization: canary-canary-canary-more then", ~"Authorization: [REDACTED] then"},
            {~"authorization=Api-Key abc then", ~"authorization=[REDACTED] then"},
            {~"authorization=ApiKey abc then", ~"authorization=[REDACTED] then"},
            {~"the bearer token is not valid", ~"the bearer [REDACTED] is not valid"},
            {
                ~"invalid header value Bearer abc then",
                ~"invalid header value Bearer [REDACTED] then"
            },
            {~"bearer basic abc", ~"bearer [REDACTED]"},
            {~"the token is not valid", ~"the token is not valid"},
            {~"basic access was denied", ~"basic access was denied"},
            {~"user alice was not found", ~"user alice was not found"},
            {~"", ~""}
        ]
    ].

finds_a_secret_in_each_of_its_forms_test_() ->
    [
        {Title, ?_assertEqual(~"a [REDACTED] b", permitio_redact:text(Text, hidden([Secret])))}
     || {Title, Secret, Text} <- [
            {"as it is", ~"s3", ~"a s3 b"},
            {"in JSON", ~B(p"w\d), ~B(a p\"w\\d b)},
            {"in a URL", ~"p w/é", ~"a p%20w%2F%C3%A9 b"},
            {"line break", ~"pass\nword", ~"a pass\nword b"},
            {"line break in JSON", ~"pass\nword", ~B(a pass\nword b)},
            {"space at the ends", ~" pass word\n", ~"a pass word b"},
            {"wrapped at a space", ~"my pass word", ~"a my\npass word b"},
            {"wrapped with two characters", ~"my pass word", ~"a my pass\r\nword b"},
            {"wrapped twice", ~"my pass word", <<"a my\tpass", 16#2028/utf8, "word b">>},
            {"letters of several bytes", ~"密码é", ~"a 密码é b"}
        ]
    ].

finds_a_secret_without_its_scheme_test_() ->
    [
        {Title, ?_assertEqual(Clean, permitio_redact:text(Text, hidden([Secret])))}
     || {Title, Secret, Text, Clean} <- [
            {"bearer", ~"Bearer pw7", ~"a pw7 b", ~"a [REDACTED] b"},
            {"with its scheme", ~"Bearer pw7", ~"a Bearer pw7 b", ~"a [REDACTED] b"},
            {"small letters", ~"basic cHc3", ~"a cHc3 b", ~"a [REDACTED] b"},
            {"spaces", ~" TOKEN \t pw 7\n", ~"a pw 7 b", ~"a [REDACTED] b"},
            {"in a URL", ~"Bearer p/w", ~"a p%2Fw b", ~"a [REDACTED] b"},
            {"no scheme", ~"other pw7", ~"a pw7 b", ~"a pw7 b"},
            {"longer word", ~"bearers pw7", ~"a pw7 b", ~"a pw7 b"},
            {"nothing after it", ~"Bearer ", ~"a b", ~"a b"}
        ]
    ].

replaces_only_all_of_a_whole_secret_test_() ->
    [
        {Text, ?_assertEqual(Clean, permitio_redact:text(Text, hidden([{whole, ~"Token 1/2"}])))}
     || {Text, Clean} <- [
            {~"a Token 1/2 b", ~"a [REDACTED] b"},
            {~"a Token%201%2F2 b", ~"a [REDACTED] b"},
            {~"a 1/2 b", ~"a 1/2 b"}
        ]
    ].

takes_the_longest_of_the_secrets_test() ->
    Secrets = hidden([~"pass", ~"pass word", ~"pass word 2"]),
    ?assertEqual(~"a [REDACTED] b", permitio_redact:text(~"a pass word 2 b", Secrets)).

a_secret_without_a_visible_character_replaces_nothing_test_() ->
    [
        ?_assertEqual(~"a b\\nc", permitio_redact:text(~"a b\\nc", hidden([Secret])))
     || Secret <- [~"", ~" ", ~"\n", <<0>>, <<16#A0/utf8>>]
    ].

a_placeholder_key_is_no_secret_test() ->
    ?assertEqual([], permitio_redact:key(permitio_hidden:wrap(~"test"))),
    ?assertEqual([], permitio_redact:key(permitio_hidden:wrap(~"7letter"))),
    [Key] = permitio_redact:key(permitio_hidden:wrap(~"8letters")),
    ?assertEqual(~"a [REDACTED] b", permitio_redact:text(~"a 8letters b", [Key])).

keeps_a_text_on_one_line_test_() ->
    [
        {Title, ?_assertEqual(~"a b c", text(<<"a", Break/binary, "b c", Break/binary>>))}
     || {Title, Break} <- [
            {"line break", ~"\n"},
            {"several", ~"\r\n\r\n"},
            {"zero byte", <<0>>},
            {"escape", ~"\e"},
            {"next line", <<16#85/utf8>>},
            {"line separator", <<16#2028/utf8>>},
            {"paragraph separator", <<16#2029/utf8>>},
            {"right to left", <<16#202E/utf8>>},
            {"isolate", <<16#2066/utf8>>}
        ]
    ].

replaces_bytes_that_are_not_utf8_test_() ->
    [
        ?_assertEqual(Clean, text(Text))
     || {Text, Clean} <- [
            {<<"a", 255, "b">>, <<"a", 16#FFFD/utf8, "b">>},
            {<<"a", 16#C3>>, <<"a", 16#FFFD/utf8>>},
            {<<16#E9, "t", 16#E9>>, <<16#FFFD/utf8, "t", 16#FFFD/utf8>>},
            {<<16#1F600/utf8>>, <<16#1F600/utf8>>}
        ]
    ].

%%% Long texts

cuts_a_long_text_after_the_secrets_test() ->
    Text = <<(copies(1010, ~"x"))/binary, ?KEY, (copies(100, ~"y"))/binary>>,
    ?assertEqual(<<(copies(1010, ~"x"))/binary, "[REDACTED]y...">>, text(Text)).

cuts_a_long_text_between_two_characters_test_() ->
    [
        {Title, ?_assertEqual(Clean, text(Text))}
     || {Title, Text, Clean} <- [
            {"longest", copies(1024, ~"x"), copies(1024, ~"x")},
            {"longest of four bytes each", copies(1024, <<16#1F600/utf8>>),
                copies(1024, <<16#1F600/utf8>>)},
            {"one more", copies(1025, ~"x"), <<(copies(1021, ~"x"))/binary, "...">>},
            {"one more of two bytes each", copies(1025, ~"é"), <<
                (copies(1021, ~"é"))/binary, "..."
            >>},
            {"marks on one letter", <<"e", (copies(5000, <<16#301/utf8>>))/binary>>,
                <<"e", (copies(1020, <<16#301/utf8>>))/binary, "...">>}
        ]
    ].

%%% JSON

finds_a_secret_in_any_place_of_a_value_test_() ->
    [
        {Json, fun() ->
            Filled = lists:foldl(
                fun({Letter, Secret}, Text) -> binary:replace(Text, Letter, Secret, [global]) end,
                Json,
                [{~"K", <<?KEY>>}, {~"S", ~"s3"}]
            ),
            {ok, Value} = permitio_json:decode(Filled),
            Clean = iolist_to_binary(io_lib:format("~0tp", [json(Value)])),
            ?assertEqual(nomatch, binary:match(Clean, [~"canary", ~"s3"]), Clean),
            ?assertNotEqual(nomatch, binary:match(Clean, ?MARK), Clean)
        end}
     || Json <- [
            ~B("K"),
            ~B("xKx"),
            ~B({"K": 1, "S": {"xSx": [{"K S": null}]}}),
            ~B([[[["K", ["S"]]]]]),
            ~B({"a": "Bearer K", "b": "Basic S", "c": "Token S", "d": "Digest K"}),
            ~B({"body": "{\"token\": \"S\", \"key\": \"K\"}"}),
            ~B({"url": "https://user:S@example.com/K?t=S#K"}),
            ~B("K\nS\u2028K\u0000S"),
            ~B({"Authorization": {"a": ["K"]}, "K\n": "\tS"})
        ]
    ].

finds_a_secret_in_a_number_test_() ->
    [
        {Number, fun() ->
            {ok, Value} = permitio_json:decode(<<"[", Number/binary, "]">>),
            ?assertEqual([?MARK], permitio_redact:json(Value, hidden([~"1234567000"])))
        end}
     || Number <- [
            ~"1234567000",
            ~"-1234567000",
            ~"1234567000.0",
            ~"1234567000.50",
            ~"1.234567E9",
            ~"1.234567e+9",
            ~"0.1234567e10",
            ~"91234567000",
            ~"12345670001234567000123"
        ]
    ].

finds_a_secret_with_an_exponent_in_a_number_test() ->
    ?assertEqual([?MARK], permitio_redact:json([1.5e9], hidden([~"1.5e9"]))).

keeps_other_values_test_() ->
    [
        ?_assertEqual(Value, permitio_redact:json(Value, hidden([~"1234567000"])))
     || Value <- [
            ~"a",
            12345,
            -1.5e300,
            0.0,
            true,
            null,
            [],
            #{},
            [1, ~"a", [null, #{~"b" => [false]}]],
            #{~"" => ~"", ~"start" => 0, ~"end" => 12}
        ]
    ].

keeps_a_number_that_has_no_secret_to_look_for_test() ->
    ?assertEqual([1, 2.5], permitio_redact:json([1, 2.5], [])).

replaces_the_value_of_an_authorization_field_test_() ->
    [
        {Name,
            ?_assertMatch(
                #{~"b" := 1, Key := ?MARK}, json(#{Name => #{~"scheme" => ~"abc"}, ~"b" => 1})
            )}
     || {Name, Key} <- [
            {~"Authorization", ~"Authorization"},
            {~"authorization ", ~"authorization"},
            {~"HTTP_AUTHORIZATION", ~"HTTP_AUTHORIZATION"},
            {~"Proxy-Authorization", ~"Proxy-Authorization"},
            {~"Authorization:", ~"Authorization:"},
            {~"'Authorization'", ~"'Authorization'"},
            {~"Authorization\0", ~"Authorization"}
        ]
    ].

keeps_the_value_of_a_field_with_another_name_test() ->
    Value = #{~"authorization_model" => ~"rbac", ~"reauthorizations" => 2},
    ?assertEqual(Value, json(Value)).

cuts_a_value_that_is_too_deep_test_() ->
    [
        {Title, ?_assertEqual(Clean, json(Value))}
     || {Title, Value, Clean} <- [
            {"deepest", nested(50, 1), nested(50, 1)},
            {"list in the deepest list", nested(50, []), nested(50, ~"...")},
            {"map in the deepest list", nested(50, #{}), nested(50, ~"...")},
            {"far too deep", nested(199, 1), nested(50, ~"...")},
            {"next to a deep one", [nested(49, 1), [2]], [nested(49, 1), [2]]}
        ]
    ].

leaves_out_what_is_too_long_test() ->
    Report = #{~"code" => ~"A", ~"message" => copies(200, ~"x")},
    Clean = json(#{~"reports" => lists:duplicate(3000, Report), ~"z" => 1}),
    #{~"reports" := Reports} = Clean,
    ?assertEqual([~"reports"], maps:keys(Clean)),
    ?assertEqual([Report], lists:usort(Reports)),
    ?assert(length(Reports) > 200),
    ?assert(length(Reports) < 400).

leaves_out_the_last_names_test() ->
    Names = #{integer_to_binary(N) => N || N <- lists:seq(100_000, 130_000)},
    Clean = json(Names),
    ?assertEqual(Clean, maps:intersect(Names, Clean)),
    ?assert(maps:size(Clean) > 3000),
    ?assert(maps:size(Clean) < 5000),
    ?assertEqual(100_000 + maps:size(Clean) - 1, lists:max(maps:values(Clean))).

%% Each value is as long as an error reply can be.
cleans_a_hostile_value_in_a_short_time_test_() ->
    [
        {
            binary:part(Part, 0, min(20, byte_size(Part))),
            {timeout, 10, fun() ->
                Items = copies(1_048_576 div byte_size(Part), Part),
                {ok, Value} = permitio_json:decode(<<"[", Items/binary, "0]">>),
                ?assert(is_list(permitio_redact:json(Value, hidden([~"s3", ~"s"]))))
            end}
        }
     || Part <- [
            ~"[],",
            ~"{},",
            <<(copies(200, ~"["))/binary, (copies(200, ~"]"))/binary, ",">>,
            ~"1.5e9,",
            <<(copies(999, ~"9"))/binary, ",">>,
            <<"\"bearer", (copies(500_000, ~" "))/binary, "\",">>,
            <<"\"authorization", (copies(500_000, ~" "))/binary, "x\",">>,
            <<"\"authorization:", (copies(500_000, ~" "))/binary, "\",">>,
            <<"\"authorization:", (copies(500_000, ~"'"))/binary, ",\",">>,
            <<"\"authorization: token", (copies(500_000, ~" "))/binary, ",\",">>,
            <<"\"", (copies(70_000, ~"bearer "))/binary, "\",">>,
            <<"\"", (copies(30_000, ~"authorization: "))/binary, "\",">>,
            <<"{\"authorization", (copies(500_000, ~" "))/binary, "x\": 1},">>,
            <<"{\"", (copies(35_000, ~"authorization "))/binary, "x\": 1},">>,
            <<"\"", (copies(250_000, ~"s3"))/binary, "\",">>,
            <<"\"", (copies(250_000, ~"\\n"))/binary, "\",">>
        ]
    ].

looks_for_many_secrets_in_a_short_time_test_() ->
    {timeout, 10, fun() ->
        Secrets = [<<"secret-", (integer_to_binary(N))/binary>> || N <- lists:seq(1, 5000)],
        Value = [~"secret-1", ~"secret-5000" | lists:duplicate(15_000, ~"a")],
        ?assertEqual(
            [?MARK, ?MARK | lists:duplicate(15_000, ~"a")],
            permitio_redact:json(Value, hidden(Secrets))
        )
    end}.

replaces_many_bad_bytes_in_a_short_time_test_() ->
    {timeout, 10,
        ?_assertEqual(
            <<(copies(1021, <<16#FFFD/utf8>>))/binary, "...">>, text(copies(1_048_576, <<255>>))
        )}.

%%% Random input. A failure shows the seed: rand:seed(exsss, Seed) gives the same input again.

no_secret_is_left_in_a_random_text_test() ->
    Seed = erlang:system_time(),
    _ = rand:seed(exsss, Seed),
    [no_secret_is_left(random_text(4), random_text(40), Seed) || _ <- lists:seq(1, ?RANDOM_INPUTS)],
    ok.

no_secret_is_left(Letters, Around, Seed) ->
    %% No random text has the letter Q, so that the test finds each part of a secret.
    Secret = <<"Q", Letters/binary, "Q">>,
    Text = <<Around/binary, Secret/binary, Around/binary>>,
    Clean = permitio_redact:text(Text, hidden([Secret])),
    ?assertEqual(nomatch, binary:match(Clean, ~"Q"), {Seed, Secret, Around}),
    ?assertEqual(Clean, permitio_redact:text(Clean, hidden([Secret])), {Seed, Secret, Around}),
    ?assertEqual([?MARK], permitio_redact:json([Secret], hidden([Secret])), {Seed, Secret}).

random_text(Longest) ->
    <<<<(random_character(rand:uniform(6)))/utf8>> || _ <- lists:seq(1, rand:uniform(Longest))>>.

random_character(1) -> 16#7F + rand:uniform(16#2FF);
random_character(2) -> lists:nth(rand:uniform(5), [0, $\t, $\r, $\n, 16#2028]);
random_character(_) -> binary:at(~B(a "\/%+&=:;'{}[]), rand:uniform(16) - 1).

nested(Depth, Value) ->
    lists:foldl(fun(_, Inner) -> [Inner] end, Value, lists:seq(1, Depth)).

copies(Count, Text) ->
    binary:copy(Text, Count).

text(Text) ->
    permitio_redact:text(Text, hidden([<<?KEY>>])).

json(Value) ->
    permitio_redact:json(Value, hidden([<<?KEY>>, ~"s3"])).

hidden(Secrets) ->
    [permitio_hidden:wrap(Secret) || Secret <- Secrets].
