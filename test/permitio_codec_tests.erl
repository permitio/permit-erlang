-module(permitio_codec_tests).

-include_lib("eunit/include/eunit.hrl").

-define(NOT_TEXT, "must be text as a binary, such as ~\"alice\"").

%%% Requests: types

writes_each_type_test_() ->
    [
        {Title, ?_assertEqual(Json, permitio_codec:to_json(Type, Value, ~"a"))}
     || {Title, Type, Value, Json} <- [
            {"text", string, ~"é", ~"é"},
            {"time", date_time, ~"2026-01-02T03:04:05Z", ~"2026-01-02T03:04:05Z"},
            {"integer", integer, -3, -3},
            {"number", number, 1.5, 1.5},
            {"number without a fraction", number, 1, 1},
            {"boolean", boolean, false, false},
            {"any value", any, [1, #{a => null}], [1, #{~"a" => null}]},
            {"model", {model, user_role_create}, #{role => ~"r"}, #{~"role" => ~"r"}},
            {"list", {list, string}, [~"a", ~"b"], [~"a", ~"b"]},
            {"empty list", {list, string}, [], []},
            {"map", {map, string}, #{a => ~"1", ~"b" => ~"2"}, #{~"a" => ~"1", ~"b" => ~"2"}},
            {"empty map", {map, any}, #{}, #{}},
            {"several texts", texts, [~"a"], [~"a"]},
            {"secret as text", secret_texts, ~"token", ~"token"},
            {"secret as headers", secret_texts, #{~"X-A" => ~"1"}, #{~"X-A" => ~"1"}}
        ]
    ].

refuses_another_type_test_() ->
    [
        {Title, ?_assertThrow({invalid_argument, Text}, permitio_codec:to_json(Type, Value, ~"a"))}
     || {Title, Type, Value, Text} <- [
            {"string for text", string, "alice", <<"a ", ?NOT_TEXT>>},
            {"atom for text", string, alice, <<"a ", ?NOT_TEXT>>},
            {"number for text", string, 1, <<"a ", ?NOT_TEXT>>},
            {"number for a time", date_time, 1767323045, <<"a ", ?NOT_TEXT>>},
            {"text that is not UTF-8", string, <<"a", 255>>, ~"a is not valid UTF-8"},
            {"float for an integer", integer, 1.0, ~"a must be an integer"},
            {"text for a number", number, ~"1", ~"a must be a number"},
            {"text for a boolean", boolean, ~"true", ~"a must be true or false"},
            {"list for a model", {model, user_create}, [{key, ~"a"}], ~"a must be a map"},
            {"list for a map", {map, any}, [{key, ~"a"}], ~"a must be a map"},
            {"text for a list", {list, string}, ~"a", ~"a must be a list"},
            {"improper list", {list, string}, [~"a" | ~"b"], ~"a must be a list"},
            {"one text for several", texts, ~"a", ~"a must be a list"},
            {"tuple for a secret", secret_texts, {bearer, ~"a"}, <<"a ", ?NOT_TEXT>>},
            {"number in a map", {map, string}, #{b => 1}, <<"a ", ?NOT_TEXT>>},
            {"null in a list", {list, string}, [~"b", null], <<"a[1] ", ?NOT_TEXT>>}
        ]
    ].

%%% Requests: fields

a_required_field_is_needed_test() ->
    refused(user_create, #{email => ~"e"}, ~"user needs the field key"),
    refused(user_create, #{key => null}, ~"user.key cannot be null here. It needs a value").

a_required_field_that_null_clears_has_to_be_named_test() ->
    Config = #{key => ~"k", name => ~"n"},
    refused(
        proxy_config_create,
        Config,
        ~"user needs the field secret: a value, or null to clear it"
    ),
    ?assertEqual(
        #{~"key" => ~"k", ~"name" => ~"n", ~"secret" => null},
        written(proxy_config_create, Config#{secret => null})
    ),
    ?assertMatch(
        #{~"secret" := ~"token"}, written(proxy_config_create, Config#{secret => ~"token"})
    ).

a_required_field_that_null_does_not_clear_is_sent_as_null_test() ->
    Approve = #{email => ~"e", key => ~"k"},
    Sent = #{~"email" => ~"e", ~"key" => ~"k", ~"attributes" => null},
    ?assertEqual(Sent, written(user_invite_approve, Approve)),
    ?assertEqual(Sent, written(user_invite_approve, Approve#{attributes => null})),
    ?assertEqual(
        Sent#{~"attributes" => #{~"a" => 1}},
        written(user_invite_approve, Approve#{attributes => #{a => 1}})
    ).

an_optional_field_is_left_out_test() ->
    ?assertEqual(#{~"key" => ~"a"}, written(user_create, #{key => ~"a"})),
    refused(
        user_create,
        #{key => ~"a", email => null},
        ~"user.email cannot be null here. Leave the field out"
    ).

an_optional_field_that_null_clears_has_three_states_test_() ->
    [
        {Title, ?_assertEqual(Sent, written(user_update, Update))}
     || {Title, Update, Sent} <- [
            {"left out", #{}, #{}},
            {"null", #{email => null}, #{~"email" => null}},
            {"value", #{email => ~"e"}, #{~"email" => ~"e"}},
            {"empty", #{email => ~"", attributes => #{}}, #{~"email" => ~"", ~"attributes" => #{}}}
        ]
    ].

a_field_that_the_api_needs_is_sent_with_its_default_test() ->
    Name = ~"no_direct_roles_on_object",
    ?assertEqual(#{Name => false}, written(role_derivation_settings, #{})),
    ?assertEqual(
        #{Name => true},
        written(role_derivation_settings, #{no_direct_roles_on_object => true})
    ).

%% Without an object, the invite gives the role in the whole tenant.
the_object_of_an_invite_is_null_only_if_it_is_left_out_test() ->
    Invite = #{email => ~"e", role_id => ~"r", tenant_id => ~"t", status => ~"pending"},
    ?assertMatch(#{~"resource_instance_id" := null}, written(user_invite_create, Invite)),
    ?assertMatch(
        #{~"resource_instance_id" := ~"i"},
        written(user_invite_create, Invite#{resource_instance_id => ~"i"})
    ),
    refused(
        user_invite_create,
        Invite#{resource_instance_id => null},
        ~"user.resource_instance_id cannot be null here. Leave the field out"
    ).

a_blank_key_of_a_role_is_refused_test_() ->
    Role = #{role => ~"r", tenant => ~"t"},
    [
        {
            lists:flatten(io_lib:format("~s of ~s: ~p", [Key, Model, Blank])),
            fun() ->
                Problem = [Path, $., atom_to_binary(Key), ~" is blank. Give its key or ID"],
                refused(Model, Given(Blank), iolist_to_binary(Problem))
            end
        }
     || Blank <- [~"", ~" ", <<16#A0/utf8, "\t">>],
        {Model, Key, Path, Given} <- [
            {user_role_create, tenant, ~"user", fun(Text) -> Role#{tenant := Text} end},
            {user_role_create, resource_instance, ~"user", fun(Text) ->
                Role#{resource_instance => Text}
            end},
            {user_role_remove, tenant, ~"user", fun(Text) -> Role#{tenant := Text} end},
            {user_create, tenant, ~"user.role_assignments[0]", fun(Text) ->
                #{key => ~"a", role_assignments => [Role#{tenant := Text}]}
            end},
            {user_role_create, tenant, ~"user", fun(Text) ->
                Role#{tenant := permitio_hidden:wrap(Text)}
            end}
        ]
    ].

undefined_and_nil_are_refused_with_what_to_do_test_() ->
    Config = #{key => ~"k", name => ~"n"},
    [
        {
            lists:flatten(io_lib:format("~s ~s in ~s", [Unset, Key, Model])),
            fun() ->
                Text = iolist_to_binary(["user.", atom_to_binary(Key), $\s, Problem]),
                refused(
                    Model,
                    Given#{Key => Unset},
                    binary:replace(Text, ~"UNSET", atom_to_binary(Unset))
                )
            end
        }
     || Unset <- [undefined, nil],
        {Model, Given, Key, Problem} <- [
            {user_create, #{}, key, "is UNSET. It needs a value"},
            {user_create, #{key => ~"a"}, email, "is UNSET. Leave the field out"},
            {user_create, #{key => ~"a"}, role_assignments, "is UNSET. Leave the field out"},
            {user_update, #{}, email, "is UNSET. Leave the field out, or use null to clear it"},
            {proxy_config_create, Config, secret, "is UNSET. Give a value, or null to clear it"},
            {user_invite_approve, #{email => ~"e", key => ~"k"}, attributes,
                "is UNSET. Leave the field out"}
        ]
    ].

a_field_has_the_name_of_the_api_test() ->
    ?assertEqual(
        #{~"name" => ~"n", ~"extends" => [~"viewer"]},
        written(role_block_editable, #{name => ~"n", extended_roles => [~"viewer"]})
    ).

a_field_that_the_model_does_not_have_is_refused_test_() ->
    [
        {Title, fun() -> refused(user_create, Given, Text) end}
     || {Title, Given, Text} <- [
            {"unknown", #{key => ~"a", mail => ~"e"}, ~"user has no field mail"},
            {"known text", #{key => ~"a", ~"email" => ~"e"},
                ~"user needs the atom email as a key, not a text"},
            {"unknown text", #{key => ~"a", ~"mail" => ~"e"},
                ~"user has a key that is not an atom"},
            {"number", #{key => ~"a", 1 => ~"e"}, ~"user has a key that is not an atom"}
        ]
    ].

%%% Requests: maps with any names, and free data

names_can_be_atoms_or_texts_and_not_both_test_() ->
    Attributes = fun(Map) -> written(user_create, #{key => ~"a", attributes => Map}) end,
    [
        ?_assertMatch(
            #{~"attributes" := #{~"a" := #{~"b" := 1}, ~"c" := 2}},
            Attributes(#{a => #{~"b" => 1}, ~"c" => 2})
        )
        | [
            {Title, fun() ->
                refused(
                    user_create,
                    #{key => ~"a", attributes => Map},
                    <<"user.attributes ", Problem/binary>>
                )
            end}
         || {Title, Map, Problem} <- [
                {"twice", #{a => 1, ~"a" => 2}, ~"has one name as an atom and as a text"},
                {"twice inside", #{x => [#{a => 1, ~"a" => 1}]},
                    ~"has one name as an atom and as a text"},
                {"string", #{"a" => 1}, ~"has a name that is neither an atom nor a text"},
                {"number", #{1 => 1}, ~"has a name that is neither an atom nor a text"},
                {"not UTF-8", #{<<255>> => 1}, ~"is not valid UTF-8"}
            ]
        ]
    ].

free_data_keeps_each_json_value_test() ->
    Data = [null, true, false, ~"é", 1, 1.5, [], #{}, "abc", #{a => [#{b => null}]}],
    ?assertEqual(
        [null, true, false, ~"é", 1, 1.5, [], #{}, [97, 98, 99], #{~"a" => [#{~"b" => null}]}],
        permitio_codec:free(Data, ~"context")
    ).

free_data_refuses_what_json_does_not_have_test_() ->
    Problem =
        <<"context has a value that JSON does not have. ",
            "Use text as a binary, a number, a boolean, null, a list or a map">>,
    [
        {Title,
            ?_assertThrow(
                {invalid_argument, Problem}, permitio_codec:free(#{a => [Value]}, ~"context")
            )}
     || {Title, Value} <- [
            {"atom", active},
            {"undefined", undefined},
            {"nil", nil},
            {"tuple", {2026, 1, 2}},
            {"process", self()},
            {"function with an argument", fun(X) -> X end},
            {"improper list", [1 | 2]},
            {"bits", <<1:3>>}
        ]
    ] ++
        [
            ?_assertThrow(
                {invalid_argument, ~"context is not valid UTF-8"},
                permitio_codec:free(#{a => <<255>>}, ~"context")
            )
        ].

a_number_that_the_api_stores_fits_into_64_bits_test_() ->
    Attributes = fun(Value) -> #{key => ~"a", attributes => #{a => [Value]}} end,
    [
        ?_assertMatch(
            #{~"attributes" := #{~"a" := [Fits]}}, written(user_create, Attributes(Fits))
        )
     || Fits <- [-(1 bsl 63), 1 bsl 64 - 1, 18446744073709549568.0, -9223372036854774784.0]
    ] ++
        [
            ?_test(
                refused(
                    user_create,
                    Attributes(Large),
                    ~"user.attributes has a number that does not fit into 64 bits. Send it as text"
                )
            )
         || Large <- [-(1 bsl 63) - 1, 1 bsl 64, 18446744073709551616.0, -9223372036854775808.0]
        ].

a_number_in_a_check_has_any_size_test() ->
    Numbers = [1 bsl 200, -(1 bsl 200), 1.0e300],
    ?assertEqual(#{~"a" => Numbers}, permitio_codec:free(#{a => Numbers}, ~"context")).

free_data_has_200_levels_and_no_more_test_() ->
    Problem = ~"a has more than 200 levels of lists and maps",
    Check = fun(Value) -> permitio_codec:free(Value, ~"a") end,
    Stored = fun(Type) -> fun(Value) -> permitio_codec:to_json(Type, Value, ~"a") end end,
    [
        {Title, fun() ->
            _ = Write(nested(Wrap, 200)),
            ?assertThrow({invalid_argument, Problem}, Write(nested(Wrap, 201)))
        end}
     || {Title, Write, Wrap} <- [
            {"maps of a check", Check, fun in_a_map/1},
            {"lists of a check", Check, fun in_a_list/1},
            {"stored maps", Stored({map, any}), fun in_a_map/1},
            {"stored value", Stored(any), fun in_a_list/1}
        ]
    ].

in_a_map(Value) -> #{a => Value}.

in_a_list(Value) -> [Value].

nested(Wrap, Levels) ->
    lists:foldl(fun(_, Value) -> Wrap(Value) end, 1, lists:seq(1, Levels)).

what_is_sent_with_all_levels_can_be_read_test() ->
    Json = permitio_codec:to_json(
        {model, user_create}, #{key => ~"a", attributes => nested(fun in_a_map/1, 200)}, ~"user"
    ),
    Text = iolist_to_binary(permitio_json:encode(#{~"data" => [Json]})),
    ?assertMatch({ok, _}, permitio_json:decode(Text)).

%%% Requests: hidden values and messages

hidden_values_are_opened_test() ->
    Hide = fun permitio_hidden:wrap/1,
    ?assertEqual(
        #{~"key" => ~"a", ~"email" => ~"e", ~"attributes" => #{~"a" => [~"b"]}},
        written(
            user_create,
            Hide(#{key => ~"a", email => Hide(~"e"), attributes => Hide(#{a => [Hide(~"b")]})})
        )
    ),
    ?assertEqual(#{~"a" => 1}, permitio_codec:free(Hide(#{a => Hide(1)}), ~"context")).

a_message_says_where_the_mistake_is_test_() ->
    Roles = #{key => ~"a", role_assignments => [#{role => ~"r"}, #{tenant => ~"t"}]},
    Actions = #{key => ~"a", name => ~"n", actions => #{private_name => #{name => 1}}},
    [
        ?_test(refused(user_create, Roles, ~"user.role_assignments[1] needs the field role")),
        %% The name in a map of the caller can be personal data, so it is not in the text.
        ?_test(refused(resource_create, Actions, <<"user.actions.name ", ?NOT_TEXT>>)),
        ?_assertThrow(
            {invalid_argument, <<"users[1][0] ", ?NOT_TEXT>>},
            permitio_codec:to_json({list, {list, string}}, [[], [1]], ~"users")
        )
    ].

%%% Replies: types

reads_each_type_test_() ->
    [
        {Title, ?_assertEqual(Value, permitio_codec:from_json(Type, Json, ~"a"))}
     || {Title, Type, Json, Value} <- [
            {"text", string, ~"a", ~"a"},
            {"value of an enum that is newer than this SDK", string, ~"new", ~"new"},
            {"integer", integer, 1 bsl 70, 1 bsl 70},
            {"number", number, 1.5, 1.5},
            {"number without a fraction", number, 1, 1},
            {"boolean", boolean, true, true},
            {"any value", any, #{~"a" => [null]}, #{~"a" => [null]}},
            {"null as any value", any, null, null},
            {"list", {list, integer}, [1, 2], [1, 2]},
            {"map", {map, {list, string}}, #{~"b" => [~"c"]}, #{~"b" => [~"c"]}},
            {"one text", texts, ~"a", [~"a"]},
            {"several texts", texts, [~"a", ~"b"], [~"a", ~"b"]},
            {"secret as text", secret_texts, ~"token", ~"token"},
            {"secret as headers", secret_texts, #{~"X-A" => ~"1"}, #{~"X-A" => ~"1"}},
            {"model", {model, user_role}, #{~"role" => ~"r", ~"tenant" => ~"t"}, #{
                role => ~"r", tenant => ~"t"
            }}
        ]
    ].

another_type_in_a_reply_is_unexpected_test_() ->
    [
        {Title,
            ?_assertThrow({unexpected_response, Text}, permitio_codec:from_json(Type, Json, ~"a"))}
     || {Title, Type, Json, Text} <- [
            {"number for text", string, 1, ~"a is not text"},
            {"null for text", string, null, ~"a is not text"},
            {"text for an integer", integer, ~"1", ~"a is not an integer"},
            {"decimal for an integer", integer, 1.0, ~"a is not an integer"},
            {"text for a number", number, ~"1", ~"a is not a number"},
            {"text for a boolean", boolean, ~"true", ~"a is not true or false"},
            {"number for a boolean", boolean, 1, ~"a is not true or false"},
            {"number for a time", date_time, 1, ~"a is not a time"},
            {"map for a list", {list, string}, #{}, ~"a is not a list"},
            {"list for a map", {map, string}, [], ~"a is not a map"},
            {"list for a model", {model, user_role}, [], ~"a is not a map"},
            {"null in a map", {map, string}, #{~"private" => null}, ~"a is not text"},
            {"null in a list", {list, string}, [~"b", null], ~"a[1] is not text"},
            {"number for several texts", texts, 1, ~"a is not a list"},
            {"number for a secret", secret_texts, 1, ~"a is not text or a map"}
        ]
    ].

reads_times_test_() ->
    [
        {
            binary_to_list(Text),
            ?_assertEqual(Read, permitio_codec:from_json(date_time, Text, ~"a"))
        }
     || {Text, Read} <- [
            {~"2026-01-02T03:04:05Z", ~"2026-01-02T03:04:05Z"},
            {~"2026-01-02T03:04:05", ~"2026-01-02T03:04:05Z"},
            {~"2026-01-02T03:04:05.123456", ~"2026-01-02T03:04:05.123456Z"},
            {~"2026-01-02T03:04:05.123456+00:00", ~"2026-01-02T03:04:05.123456+00:00"},
            {~"2028-02-29T23:59:60-11:30", ~"2028-02-29T23:59:60-11:30"},
            {~"2026-01-02t03:04:05z", ~"2026-01-02t03:04:05z"}
        ]
    ].

every_time_that_is_read_can_be_used_test() ->
    Time = permitio_codec:from_json(date_time, ~"2026-01-02T03:04:05.5", ~"a"),
    ?assertEqual(
        1767323045500,
        calendar:rfc3339_to_system_time(binary_to_list(Time), [{unit, millisecond}])
    ).

refuses_what_is_no_time_test_() ->
    [
        {
            lists:flatten(io_lib:format("~p", [Text])),
            ?_assertThrow(
                {unexpected_response, ~"a is not a time"},
                permitio_codec:from_json(date_time, Text, ~"a")
            )
        }
     || Text <- [
            ~"",
            ~"now",
            ~"2026-01-02",
            ~"2026-02-30T03:04:05Z",
            ~"2026-01-02T24:04:05Z",
            ~"2026-01-02T03:60:05Z",
            ~"2026-01-02T03:04:61Z",
            ~"2026-01-02T03:04:05+25:00",
            ~"2026-01-02 03:04:05Z",
            ~"2026-01-02T03:04:05Z\n",
            ~"x2026-01-02T03:04:05Z"
        ]
    ].

%%% Replies: fields

a_required_field_of_a_reply_has_to_be_there_test() ->
    Role = #{~"role" => ~"r", ~"tenant" => ~"t"},
    unexpected(user_role, maps:remove(~"tenant", Role), ~"tenant is missing"),
    unexpected(user_role, Role#{~"tenant" => null}, ~"tenant is null").

a_required_field_of_a_reply_can_be_null_if_the_api_says_so_test() ->
    Config = proxy_config(),
    ?assertMatch(#{secret := null}, read(proxy_config_read, Config#{~"secret" => null})),
    unexpected(proxy_config_read, maps:remove(~"secret", Config), ~"secret is missing").

every_optional_field_of_a_reply_is_in_the_map_test() ->
    #{attributes := Attributes} = User = read(user_read, user()),
    ?assertEqual(#{}, Attributes()),
    ?assertEqual(
        #{
            key => ~"a",
            id => ~"1",
            organization_id => ~"o",
            project_id => ~"p",
            environment_id => ~"e",
            created_at => ~"2026-01-02T03:04:05Z",
            updated_at => ~"2026-01-02T03:04:05Z",
            attributes => Attributes,
            associated_tenants => [],
            roles => [],
            email => null,
            first_name => null,
            last_name => null
        },
        User
    ).

null_and_a_missing_optional_field_are_the_same_in_a_reply_test() ->
    Nulls = #{Name => null || Name <- [~"attributes", ~"roles", ~"email", ~"associated_tenants"]},
    ?assertEqual(read(user_read, user()), read(user_read, maps:merge(user(), Nulls))).

a_field_that_the_sdk_does_not_know_is_left_out_test() ->
    ?assertEqual(
        #{role => ~"r", tenant => ~"t"},
        read(user_role, #{~"role" => ~"r", ~"tenant" => ~"t", ~"a_later_field" => 1})
    ).

personal_data_and_credentials_of_a_reply_are_hidden_test() ->
    #{email := Email, attributes := Attributes, key := ~"a"} =
        read(user_read, (user())#{~"email" => ~"e", ~"attributes" => #{~"n" => 1}}),
    ?assertEqual({~"e", #{~"n" => 1}}, {Email(), Attributes()}),
    Config =
        #{secret := Secret, auth_mechanism := ~"Bearer"} =
        read(proxy_config_read, proxy_config()),
    ?assertEqual(~"token", Secret()),
    ?assertMatch(#{secret := ~"token"}, permitio:reveal(Config)).

a_model_for_both_directions_can_be_sent_as_it_was_read_test_() ->
    Rule = #{
        ~"http_method" => ~"get",
        ~"resource" => ~"r",
        ~"url" => ~"u",
        ~"headers" => #{~"X-A" => ~"1"}
    },
    [
        {Title, fun() ->
            Read = read(Model, Json),
            ?assertEqual(lists:sort(Keys), lists:sort(maps:keys(Read))),
            ?assertEqual(Sent, written(Model, Read))
        end}
     || {Title, Model, Json, Keys, Sent} <- [
            {"nothing is set", jwks_config, #{}, [], #{}},
            {"one text is sent as a list", jwks_config, #{~"audience" => ~"a"}, [audience], #{
                ~"audience" => [~"a"]
            }},
            {"null is not set", jwks_config, #{~"ttl" => null, ~"url" => null, ~"issuer" => null},
                [], #{}},
            {"hidden value", mapping_rule, Rule#{~"priority" => null},
                [http_method, resource, url, headers], Rule}
        ]
    ].

%% A request sends the same default, so what was read can still be sent as it is.
a_field_that_is_always_sent_has_its_default_in_a_reply_test_() ->
    Settings = #{no_direct_roles_on_object => false},
    Name = ~"no_direct_roles_on_object",
    Block = #{~"id" => ~"1", ~"users_with_role" => [], ~"when" => #{}},
    [
        {"missing", ?_assertEqual(Settings, read(role_derivation_settings, #{}))},
        {"null", ?_assertEqual(Settings, read(role_derivation_settings, #{Name => null}))},
        {"in another model",
            ?_assertMatch(#{settings := Settings}, read(derived_role_block_read, Block))}
    ].

a_message_about_a_reply_says_where_the_mistake_is_test_() ->
    Tenants = [
        #{~"tenant" => ~"t", ~"status" => ~"active", ~"roles" => []},
        #{~"tenant" => ~"t", ~"status" => ~"active", ~"roles" => [~"r", 1]}
    ],
    User = (user())#{~"associated_tenants" => Tenants},
    [
        ?_test(unexpected(user_read, User, ~"associated_tenants[1].roles[1] is not text")),
        ?_assertThrow(
            {unexpected_response, ~"data[0].associated_tenants[1].roles[1] is not text"},
            permitio_codec:from_json({list, {model, user_read}}, [User], ~"data")
        ),
        ?_test(unexpected(user_read, [], ~"the reply is not a map"))
    ].

%%% Secrets

finds_the_texts_of_the_fields_that_are_secret_test_() ->
    [
        {Title, ?_assertEqual(Secrets, lists:sort(permitio_codec:secrets(Type, Json)))}
     || {Title, Type, Json, Secrets} <- [
            {"text", {model, webhook_update}, #{~"url" => ~"u", ~"bearer_token" => ~"t"}, [~"t"]},
            {"headers", {model, proxy_config_create}, #{~"secret" => #{~"A" => ~"1", ~"B" => ~"2"}},
                [~"1", ~"2"]},
            {"null", {model, proxy_config_create}, #{~"secret" => null}, []},
            {"left out", {model, webhook_update}, #{~"url" => ~"u"}, []},
            {"in a model in a model", {model, elements_config_create},
                #{~"webhook" => #{~"bearer_token" => ~"t"}}, [~"t"]},
            {"in a list", {list, {model, webhook_update}},
                [#{~"bearer_token" => ~"t"}, #{~"bearer_token" => ~"s"}], [~"s", ~"t"]},
            {"in a map", {map, {model, webhook_update}}, #{~"a" => #{~"bearer_token" => ~"t"}}, [
                ~"t"
            ]},
            {"personal data is no credential", {model, user_create}, #{~"email" => ~"e"}, []},
            {"no model", string, ~"a", []}
        ]
    ].

%%% Helpers for the other modules

known_refuses_other_keys_test_() ->
    Known = fun(Value) -> permitio_codec:known([context], Value, ~"the options") end,
    [
        ?_assertEqual(ok, Known(#{})),
        ?_assertEqual(ok, Known(#{context => #{}})),
        ?_assertThrow({invalid_argument, ~"the options has no field user"}, Known(#{user => 1})),
        ?_assertThrow(
            {invalid_argument, ~"the options needs the atom context as a key, not a text"},
            Known(#{~"context" => 1})
        ),
        ?_assertThrow({invalid_argument, ~"the options must be a map"}, Known([]))
    ].

not_blank_refuses_every_kind_of_space_test_() ->
    Blank = {invalid_argument, ~"key is blank"},
    Spaces =
        [16#1680, 16#2028, 16#2029, 16#202F, 16#205F, 16#3000, 16#85, 16#A0] ++
            lists:seq(9, 13) ++ lists:seq(16#1C, 16#20) ++ lists:seq(16#2000, 16#200A),
    [
        {
            integer_to_list(Char, 16),
            ?_assertThrow(Blank, permitio_codec:not_blank(<<Char/utf8, " ">>, ~"key"))
        }
     || Char <- Spaces
    ] ++
        [
            ?_assertThrow(Blank, permitio_codec:not_blank(~"", ~"key")),
            ?_assertEqual(~" a ", permitio_codec:not_blank(~" a ", ~"key"))
        ].

the_name_of_a_key_test() ->
    ?assertEqual(~"a", permitio_codec:key(a)),
    ?assertEqual(~"key that is not an atom", permitio_codec:key(~"private")),
    ?assertEqual(~"a", permitio_codec:key(a, ~"attributes")),
    ?assertEqual(~"a", permitio_codec:key(~"a", ~"attributes")).

refuse_and_unexpected_join_the_place_and_the_problem_test() ->
    ?assertThrow({invalid_argument, ~"a.b is c"}, permitio_codec:refuse(["a", $., ~"b"], "is c")),
    ?assertThrow({unexpected_response, ~"a is c"}, permitio_codec:unexpected(~"a", ~"is c")),
    ?assertThrow({unexpected_response, ~"the reply is c"}, permitio_codec:unexpected(~"", ~"is c")).

%%% What the tests share

written(Model, Value) ->
    permitio_codec:to_json({model, Model}, Value, ~"user").

refused(Model, Value, Text) ->
    ?assertThrow({invalid_argument, Text}, written(Model, Value)).

read(Model, Json) ->
    permitio_codec:from_json({model, Model}, Json, ~"").

unexpected(Model, Json, Text) ->
    ?assertThrow({unexpected_response, Text}, read(Model, Json)).

user() ->
    #{
        ~"key" => ~"a",
        ~"id" => ~"1",
        ~"organization_id" => ~"o",
        ~"project_id" => ~"p",
        ~"environment_id" => ~"e",
        ~"created_at" => ~"2026-01-02T03:04:05",
        ~"updated_at" => ~"2026-01-02T03:04:05Z"
    }.

proxy_config() ->
    (user())#{~"name" => ~"n", ~"auth_mechanism" => ~"Bearer", ~"secret" => ~"token"}.
