-module(permitio_url_tests).

-include_lib("eunit/include/eunit.hrl").

-define(RANDOM_INPUTS, 1000).
-define(ROLES, ~"/v2/facts/users/{user_id}/roles").
-define(SLASH, ~"user_id has a slash or a control character").
-define(STRICT, <<
    "user_id has a slash, a control character, one of \\ ? #, an escape such as %2F, or a ",
    "semicolon at its end"
>>).
-define(DOTS, ~"user_id has a part that is . or ..").

%%% Paths

puts_each_argument_into_its_place_test() ->
    Template = ~"/v2/schema/{proj_id}/{env_id}/roles/{role_id}",
    Arguments = #{~"role_id" => ~"r", ~"proj_id" => ~"p", ~"env_id" => ~"e"},
    ?assertEqual(~"/v2/schema/p/e/roles/r", permitio_url:path(Template, Arguments, lenient)).

a_path_without_arguments_stays_as_it_is_test_() ->
    [
        ?_assertEqual(Path, permitio_url:path(Path, #{}, strict))
     || Path <- [~"/allowed", ~"/.well-known/authzen-configuration", ~"/v2/api-key/scope"]
    ].

names_the_arguments_of_a_path_test() ->
    ?assertEqual([~"proj_id", ~"env_id"], permitio_url:names(~"/v2/{proj_id}/{env_id}/users")),
    ?assertEqual([], permitio_url:names(~"/allowed")).

writes_a_key_as_one_segment_test_() ->
    [
        {Title, fun() ->
            Path = <<"/v2/facts/users/", Segment/binary, "/roles">>,
            ?assertEqual(Path, path(Key, lenient)),
            ?assertEqual(Path, path(Key, strict))
        end}
     || {Title, Key, Segment} <- [
            {"letters, digits and marks that stay", ~"aZ09-._~", ~"aZ09-._~"},
            {"email", ~"alice@example.com", ~"alice%40example.com"},
            {"space", ~"a b", ~"a%20b"},
            {"plus", ~"a+b", ~"a%2Bb"},
            {"semicolon inside", ~"a;b", ~"a%3Bb"},
            {"marks of a query", ~"a:b|c&d=e", ~"a%3Ab%7Cc%26d%3De"},
            {"three dots", ~"...", ~"..."},
            {"dot at the start", ~".a", ~".a"},
            {"dots inside", ~"a..b", ~"a..b"},
            {"percent sign at the end", ~"100%", ~"100%25"},
            {"percent sign that is no escape", ~"5%2", ~"5%252"},
            {"two bytes", ~"été", ~"%C3%A9t%C3%A9"},
            {"three bytes", ~"密", ~"%E5%AF%86"},
            {"four bytes", <<16#1F600/utf8>>, ~"%F0%9F%98%80"},
            {"name in braces", ~"{user_id}", ~"%7Buser_id%7D"}
        ]
    ].

a_long_key_is_whole_test() ->
    Key = binary:copy(~"k", 8000),
    ?assertEqual(<<"/v2/facts/users/", Key/binary, "/roles">>, path(Key, strict)).

refuses_what_a_proxy_may_rewrite_only_in_strict_mode_test_() ->
    [
        {Title, fun() ->
            ?assertEqual(<<"/v2/facts/users/", Segment/binary, "/roles">>, path(Key, lenient)),
            ?assertThrow({invalid_argument, ?STRICT}, path(Key, strict))
        end}
     || {Title, Key, Segment} <- [
            {"question mark", ~"a?b", ~"a%3Fb"},
            {"number sign", ~"a#b", ~"a%23b"},
            {"backslash", ~B"a\b", ~"a%5Cb"},
            {"only a backslash", ~B"\", ~"%5C"},
            {"backslash and dots with more", ~B"a\..b", ~"a%5C..b"},
            {"backslash and three dots", ~B"a\...", ~"a%5C..."},
            {"escaped slash", ~"a%2Fb", ~"a%252Fb"},
            {"escape in small letters", ~"%2e%2e", ~"%252e%252e"},
            {"semicolon at the end", ~"a;", ~"a%3B"}
        ]
    ].

refuses_a_key_in_both_modes_test_() ->
    [
        {Title, fun() ->
            ?assertThrow({invalid_argument, Text}, path(Key, lenient)),
            ?assertThrow({invalid_argument, _}, path(Key, strict))
        end}
     || {Title, Key, Text} <- [
            {"empty", ~"", ~"user_id is blank"},
            {"space", ~" ", ~"user_id is blank"},
            {"tab and line break", ~"\t\r\n", ~"user_id is blank"},
            {"space that does not break", <<16#A0/utf8>>, ~"user_id is blank"},
            {"dot", ~".", ?DOTS},
            {"two dots", ~"..", ?DOTS},
            {"way up", ~"../tenants/t", ?DOTS},
            {"way up at the end", ~"a/..", ?DOTS},
            {"dots before a backslash", ~B"..\a", ?DOTS},
            {"dot before a backslash", ~B".\a", ?DOTS},
            {"dots after a backslash", ~B"a\..", ?DOTS},
            {"dots between backslashes", ~B"a\..\b", ?DOTS},
            {"slash", ~"/", ?SLASH},
            {"slash inside", ~"bob/roles", ?SLASH},
            {"line break", ~"a\nb", ?SLASH},
            {"line break at the end", ~"a\n", ?SLASH},
            {"zero byte", <<"a", 0, "b">>, ?SLASH},
            {"last control character of ASCII", <<"a", 16#7F>>, ?SLASH},
            {"first control character of two bytes", <<"a", 16#80/utf8>>, ?SLASH},
            {"last control character of two bytes", <<16#9F/utf8, "a">>, ?SLASH},
            {"byte that is not UTF-8", <<"a", 255>>, ~"user_id is not valid UTF-8"},
            {"half of a surrogate pair", <<16#ED, 16#A0, 16#BD>>, ~"user_id is not valid UTF-8"},
            {"string", "alice", ~"user_id must be text as a binary, such as ~\"alice\""},
            {"atom", alice, ~"user_id must be text as a binary, such as ~\"alice\""},
            {"null", null, ~"user_id must be text as a binary, such as ~\"alice\""}
        ]
    ].

characters_next_to_the_control_characters_are_fine_test_() ->
    [
        ?_assertEqual(Text, permitio_url:check(~"key", Text, strict))
     || Text <- [~"!", ~"~", <<16#A1/utf8>>, <<16#100/utf8>>, <<16#880/utf8>>]
    ].

%%% Queries

writes_a_query_in_its_order_test() ->
    Parameters = [
        {~"search", ~"a&b=c d+e#%2F"}, {~"empty", ~""}, {~"role", ~"x"}, {~"role", ~"é"}
    ],
    ?assertEqual(
        ~"?search=a%26b%3Dc%20d%2Be%23%252F&empty=&role=x&role=%C3%A9",
        permitio_url:query(Parameters)
    ).

escapes_the_name_of_a_parameter_test() ->
    ?assertEqual(~"?attr_a%20b%2F%26=1", permitio_url:query([{~"attr_a b/&", ~"1"}])).

no_parameters_are_no_query_test() ->
    ?assertEqual(~"", permitio_url:query([])).

%%% Random input. A failure shows the seed: rand:seed(exsss, Seed) gives the same input again.

a_random_key_is_refused_or_comes_back_as_one_segment_test() ->
    Seed = erlang:system_time(),
    _ = rand:seed(exsss, Seed),
    [sent_whole_or_refused(random_key(), Mode, Seed) || Mode <- modes()],
    ok.

modes() ->
    [lists:nth(1 + I rem 2, [lenient, strict]) || I <- lists:seq(1, ?RANDOM_INPUTS)].

sent_whole_or_refused(Key, Mode, Seed) ->
    try path(Key, Mode) of
        Path ->
            Segments = binary:split(Path, ~"/", [global]),
            ?assertMatch([~"", ~"v2", ~"facts", ~"users", _, ~"roles"], Segments, {Seed, Key}),
            Segment = lists:nth(5, Segments),
            ?assertEqual(Key, uri_string:unquote(Segment), Seed),
            ?assertEqual(match, re:run(Segment, ~"^[!-~]+$", [{capture, none}]), {Seed, Key}),
            ?assertNot(lists:member(Segment, [~".", ~".."]), {Seed, Key})
    catch
        throw:{invalid_argument, <<"user_id ", _/binary>>} -> ok
    end.

%% Most characters are those that mean something in a URL.
random_key() ->
    <<<<(random_character(rand:uniform(8)))/utf8>> || _ <- lists:seq(1, rand:uniform(6))>>.

random_character(1) -> rand:uniform(16#7FF);
random_character(2) -> $a;
random_character(_) -> binary:at(~B"./\%?#;2eF &=:+", rand:uniform(15) - 1).

path(Key, Mode) ->
    permitio_url:path(?ROLES, #{~"user_id" => Key}, Mode).
