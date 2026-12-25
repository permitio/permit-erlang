-module(permitio_decisions_tests).
-moduledoc false.
-include_lib("eunit/include/eunit.hrl").

%% Not valid UTF-8.
-define(BROKEN, <<"fin", 16#ED, 16#A0, 16#80>>).
-define(NOT_A_TEXT, "must be text as a binary, such as ~\"alice\"").

%% What a check sends

sends_only_what_is_set_test() ->
    ?assertEqual(sent(), check(question())).

sends_everything_that_is_set_test() ->
    Hidden = permitio_hidden:wrap(~"j@example.com"),
    User = #{
        key => ~"john",
        first_name => ~"John",
        last_name => ~"Doe",
        email => Hidden,
        attributes => permitio_hidden:wrap(#{level => 3, ~"team" => null})
    },
    Resource = #{
        type => ~"document",
        key => ~"budget",
        tenant => ~"acme",
        attributes => #{secret => false},
        context => #{tenant => ~"other"}
    },
    Check = #{user => User, action => ~"read", resource => Resource, context => #{ip => ~"::1"}},
    ?assertEqual(
        #{
            ~"user" => #{
                ~"key" => ~"john",
                ~"first_name" => ~"John",
                ~"last_name" => ~"Doe",
                ~"email" => ~"j@example.com",
                ~"attributes" => #{~"level" => 3, ~"team" => null}
            },
            ~"action" => ~"read",
            ~"resource" => #{
                ~"type" => ~"document",
                ~"key" => ~"budget",
                ~"tenant" => ~"acme",
                ~"attributes" => #{~"secret" => false},
                ~"context" => #{~"tenant" => ~"other"}
            },
            ~"context" => #{~"ip" => ~"::1"}
        },
        check(Check)
    ).

%% What the SDK reads has null for a name that is not set.
leaves_out_empty_maps_and_names_without_a_value_test() ->
    User = #{
        key => ~"john",
        email => null,
        first_name => permitio_hidden:wrap(null),
        last_name => null,
        attributes => permitio_hidden:wrap(#{})
    },
    Resource = #{type => ~"document", key => ~"budget", attributes => #{}, context => #{}},
    ?assertEqual(
        sent(), check(question(#{user => User, resource => Resource, context => #{}}))
    ).

reads_a_resource_from_a_text_test_() ->
    [
        {Text, ?_assertEqual(Expected, maps:with([~"type", ~"key"], resource(Text)))}
     || {Text, Expected} <- [
            {~"document", #{~"type" => ~"document"}},
            {~"document:budget", #{~"type" => ~"document", ~"key" => ~"budget"}},
            {~"document:a:b", #{~"type" => ~"document", ~"key" => ~"a:b"}},
            {~" d : k ", #{~"type" => ~" d ", ~"key" => ~" k "}}
        ]
    ].

sends_unusual_keys_unchanged_test_() ->
    [
        {Key, fun() ->
            Resource = #{type => ~"document", key => Key, tenant => Key},
            Sent = check(#{user => Key, action => Key, resource => Resource}),
            ?assertMatch(
                #{
                    ~"user" := #{~"key" := Key},
                    ~"action" := Key,
                    ~"resource" := #{~"key" := Key, ~"tenant" := Key}
                },
                Sent
            )
        end}
     || Key <- [~" a ", ~"a/b", ~"../x", ~"a%2Fb", ~"a:b", ~"א😀", ~"\"\\\n<&'"]
    ].

sends_numbers_of_every_size_test() ->
    Large = #{n => [1.0e20, 1.7976931348623157e308, 1 bsl 200]},
    Sent = check(#{
        user => #{key => ~"john", attributes => Large},
        action => ~"read",
        resource => #{type => ~"document", attributes => Large, context => Large},
        context => Large
    }),
    Expected = [1.0e20, 1.7976931348623157e308, 1 bsl 200],
    ?assertMatch(
        #{
            ~"user" := #{~"attributes" := #{~"n" := Expected}},
            ~"resource" := #{
                ~"attributes" := #{~"n" := Expected}, ~"context" := #{~"n" := Expected}
            },
            ~"context" := #{~"n" := Expected}
        },
        Sent
    ).

%% The tenant

finds_the_tenant_test_() ->
    Tenant = fun(Default, Resource, Form) ->
        Given = maps:merge(#{type => ~"document"}, Resource),
        maps:with(
            [~"tenant", ~"context"],
            permitio_decisions:resource(
                settings(#{default_tenant => Default}), Given, ~"resource", Form
            )
        )
    end,
    Twice = fun(Key) -> #{~"tenant" => Key, ~"context" => #{~"tenant" => Key}} end,
    [
        {Title, ?_assertEqual(Expected, Tenant(Default, Resource, Form))}
     || {Title, Default, Resource, Form, Expected} <- [
            {"the default of the client", ~"acme", #{}, one_tenant, Twice(~"acme")},
            {"its own", ~"acme", #{tenant => ~"other"}, one_tenant, Twice(~"other")},
            {"its own without a default", none, #{tenant => ~"other"}, one_tenant, Twice(~"other")},
            {"its context keeps another tenant", ~"acme", #{context => #{tenant => ~"c"}},
                one_tenant, #{~"tenant" => ~"acme", ~"context" => #{~"tenant" => ~"c"}}},
            {"its context keeps a null", ~"acme", #{context => #{~"tenant" => null}}, one_tenant, #{
                    ~"tenant" => ~"acme", ~"context" => #{~"tenant" => null}
                }},
            {"all tenants: no copy", ~"acme", #{}, all_tenants, #{~"tenant" => ~"acme"}},
            {"all tenants: its context", ~"acme", #{context => #{a => 1}}, all_tenants, #{
                ~"tenant" => ~"acme", ~"context" => #{~"a" => 1}
            }},
            {"all tenants: none is needed", none, #{}, all_tenants, #{}}
        ]
    ].

%% A tenant in a context does not say where to decide.
refuses_a_resource_without_a_tenant_if_there_is_no_default_test_() ->
    Settings = settings(#{default_tenant => none, context => #{tenant => ~"acme"}}),
    Resource = #{type => ~"document", context => #{tenant => ~"acme"}},
    Check = question(#{resource => Resource, context => #{tenant => ~"acme"}}),
    Problem = ~"has no tenant, and the client has no default tenant",
    [
        ?_assertEqual(
            <<"resource ", Problem/binary>>,
            refused(fun() -> permitio_decisions:check(Settings, Check, ~"", one_tenant) end)
        ),
        ?_assertEqual(
            <<"checks[1].resource ", Problem/binary>>,
            refused(fun() ->
                InTenant = Check#{resource := Resource#{tenant => ~"acme"}},
                permitio_decisions:checks(Settings, [InTenant, Check])
            end)
        ),
        ?_assertEqual(
            <<"objects[1] ", Problem/binary>>,
            refused(fun() ->
                Asker = permitio_decisions:asker(~"john", ~"read", #{}),
                Objects = [Resource#{tenant => ~"acme"}, Resource],
                permitio_decisions:filter(Settings, Asker, Objects)
            end)
        )
    ].

names_the_tenant_in_a_header_that_can_hold_it_test_() ->
    [
        {Tenant, [
            ?_assertEqual(Expected, permitio_decisions:tenant_header(#{~"tenant" => Tenant})),
            ?_assertEqual(
                Expected,
                permitio_decisions:tenant_header(#{~"resource" => #{~"tenant" => Tenant}})
            )
        ]}
     || {Tenant, Expected} <- [
            {~"acme", [{~"X-Tenant-ID", ~"acme"}]},
            {~"!a~:/%", [{~"X-Tenant-ID", ~"!a~:/%"}]},
            {~"a b", []},
            {~"é", []},
            {~"א", []},
            {~"a\r\nb", []},
            {~"a\n", []}
        ]
    ].

%% The context

merges_contexts_and_the_call_wins_test() ->
    Shared = #{a => 1, b => 1, n => 1, o => #{x => 1, y => #{z => 1}}, p => #{}, q => 1},
    Own = #{b => 2, n => null, ~"o" => #{y => #{w => 2}, v => 2}, p => 2, q => #{r => 2}},
    ?assertEqual(
        #{
            ~"a" => 1,
            ~"b" => 2,
            ~"n" => null,
            ~"o" => #{~"x" => 1, ~"y" => #{~"z" => 1, ~"w" => 2}, ~"v" => 2},
            ~"p" => 2,
            ~"q" => #{~"r" => 2}
        },
        map_get(~"context", check(settings(#{context => Shared}), question(#{context => Own})))
    ).

each_check_has_its_own_context_test() ->
    Settings = settings(#{context => #{region => ~"eu"}}),
    [First, Second] = permitio_decisions:checks(Settings, [
        question(#{context => #{ip => ~"::1"}}), question()
    ]),
    ?assertEqual(#{~"region" => ~"eu", ~"ip" => ~"::1"}, map_get(~"context", First)),
    ?assertEqual(#{~"region" => ~"eu"}, map_get(~"context", Second)).

%% The other questions

asks_about_a_url_test() ->
    Request = #{method => ~"GET", url => ~"https://app.example.com/a?b=c"},
    Sent = #{
        ~"user" => #{~"key" => ~"john"},
        ~"http_method" => ~"GET",
        ~"url" => ~"https://app.example.com/a?b=c",
        ~"tenant" => ~"acme"
    },
    Ask = fun(Options) ->
        permitio_decisions:url_check(settings(#{}), {~"john", Request, ~"acme"}, Options)
    end,
    ?assertEqual(Sent, Ask(#{})),
    ?assertEqual(Sent#{~"context" => #{~"a" => 1}}, Ask(#{context => #{a => 1}})).

asks_about_permissions_test() ->
    Options = #{
        tenants => [~"acme"],
        resources => [~"document:budget"],
        resource_types => [~"document", ~"__tenant"],
        context => #{a => 1}
    },
    Sent = #{
        ~"user" => #{~"key" => ~"john"},
        ~"tenants" => [~"acme"],
        ~"resources" => [~"document:budget"],
        ~"resource_types" => [~"document", ~"__tenant"],
        ~"context" => #{~"a" => 1}
    },
    ?assertEqual(Sent, permitio_decisions:permissions_query(settings(#{}), ~"john", Options)),
    ?assertEqual(
        #{~"user" => #{~"key" => ~"john"}},
        permitio_decisions:permissions_query(settings(#{}), ~"john", #{})
    ).

asks_about_objects_in_their_order_test() ->
    Settings = settings(#{context => #{a => 1}}),
    Asker = permitio_decisions:asker(#{key => ~"john"}, ~"read", #{context => #{b => 2}}),
    [First, Second] = permitio_decisions:filter(Settings, Asker, [
        ~"document:budget", #{type => ~"folder"}
    ]),
    ?assertEqual(sent(#{~"context" => #{~"a" => 1, ~"b" => 2}}), First),
    ?assertMatch(
        #{~"resource" := #{~"type" := ~"folder"}, ~"context" := #{~"a" := 1, ~"b" := 2}}, Second
    ).

%% What a check refuses

refuses_a_wrong_user_test_() ->
    Other = ~"must be text as a binary, such as ~\"alice\", or a map with a key",
    [
        {Expected, ?_assertEqual(Expected, refused(fun() -> check(question(#{user => User})) end))}
     || {User, Expected} <- [
            {~"", ~"user is blank"},
            {~" \t\n", ~"user is blank"},
            {<<"\x{A0}"/utf8>>, ~"user is blank"},
            {?BROKEN, ~"user is not valid UTF-8"},
            {null, <<"user ", Other/binary>>},
            {undefined, <<"user ", Other/binary>>},
            {"john", <<"user ", Other/binary>>},
            {42, <<"user ", Other/binary>>},
            {[], <<"user ", Other/binary>>},
            {permitio_hidden:wrap(~" "), ~"user is blank"},
            {permitio_hidden:wrap(null), <<"user ", ?NOT_A_TEXT>>},
            {permitio_hidden:wrap(#{key => ~"john"}), <<"user ", ?NOT_A_TEXT>>},
            {fun(_) -> ~"john" end, <<"user ", Other/binary>>},
            {#{}, ~"user needs the field key"},
            {#{key => ~""}, ~"user.key is blank"},
            {#{key => null}, <<"user.key ", ?NOT_A_TEXT>>},
            {#{key => undefined}, <<"user.key ", ?NOT_A_TEXT>>},
            {#{key => john}, <<"user.key ", ?NOT_A_TEXT>>},
            {#{key => 42}, <<"user.key ", ?NOT_A_TEXT>>},
            {#{key => ~"john", emial => ~"a"}, ~"user has no field emial"},
            {#{~"key" => ~"john"}, ~"user needs the atom key as a key, not a text"},
            {#{key => ~"john", ~"b" => 1}, ~"user has a key that is not an atom"},
            {#{key => ~"john", 1 => 1}, ~"user has a key that is not an atom"},
            {#{key => ~"john", email => undefined}, <<"user.email ", ?NOT_A_TEXT>>},
            {#{key => ~"john", email => ?BROKEN}, ~"user.email is not valid UTF-8"},
            {#{key => ~"john", first_name => "John"}, <<"user.first_name ", ?NOT_A_TEXT>>},
            {#{key => ~"john", last_name => ?BROKEN}, ~"user.last_name is not valid UTF-8"},
            {#{key => ~"john", attributes => null}, ~"user.attributes must be a map"},
            {#{key => ~"john", attributes => []}, ~"user.attributes must be a map"},
            {
                #{key => ~"john", attributes => #{a => [#{b => ?BROKEN}]}},
                ~"user.attributes is not valid UTF-8"
            },
            {
                #{key => ~"john", attributes => #{a => #{?BROKEN => 1}}},
                ~"user.attributes is not valid UTF-8"
            },
            {
                #{key => ~"john", attributes => #{a => 1, ~"a" => 2}},
                ~"user.attributes has one name as an atom and as a text"
            }
        ]
    ].

refuses_a_wrong_action_test_() ->
    [
        {Expected,
            ?_assertEqual(Expected, refused(fun() -> check(question(#{action => Action})) end))}
     || {Action, Expected} <- [
            {~"", ~"action is blank"},
            {~"  ", ~"action is blank"},
            {?BROKEN, ~"action is not valid UTF-8"},
            {null, <<"action ", ?NOT_A_TEXT>>},
            {read, <<"action ", ?NOT_A_TEXT>>},
            {"read", <<"action ", ?NOT_A_TEXT>>}
        ]
    ].

%% An empty key would turn a check of one object into a check of its whole type.
refuses_a_wrong_resource_test_() ->
    Type = #{type => ~"document"},
    Other = ~"must be text as a binary, such as ~\"document:report-7\", or a map with a type",
    [
        {Expected, ?_assertEqual(Expected, refused(fun() -> resource(Resource) end))}
     || {Resource, Expected} <- [
            {~"", ~"resource.type is blank"},
            {~"  ", ~"resource.type is blank"},
            {~":budget", ~"resource.type is blank"},
            {~"document:", ~"resource.key is blank"},
            {~"document: ", ~"resource.key is blank"},
            {?BROKEN, ~"resource is not valid UTF-8"},
            {null, <<"resource ", Other/binary>>},
            {undefined, <<"resource ", Other/binary>>},
            {document, <<"resource ", Other/binary>>},
            {"document", <<"resource ", Other/binary>>},
            {[], <<"resource ", Other/binary>>},
            {{~"document", ~"budget"}, <<"resource ", Other/binary>>},
            {#{}, ~"resource needs the field type"},
            {#{type => ~""}, ~"resource.type is blank"},
            {#{type => null}, <<"resource.type ", ?NOT_A_TEXT>>},
            {#{type => ~"document:budget"}, ~"resource.type has a colon. Give only the type"},
            {Type#{key => ~""}, ~"resource.key is blank"},
            {Type#{key => null}, <<"resource.key ", ?NOT_A_TEXT>>},
            {Type#{key => undefined}, <<"resource.key ", ?NOT_A_TEXT>>},
            {Type#{key => 7}, <<"resource.key ", ?NOT_A_TEXT>>},
            {Type#{tenant => ~" "}, ~"resource.tenant is blank"},
            {Type#{tenant => null}, <<"resource.tenant ", ?NOT_A_TEXT>>},
            {Type#{tenant => undefined}, <<"resource.tenant ", ?NOT_A_TEXT>>},
            {Type#{tennant => ~"acme"}, ~"resource has no field tennant"},
            {Type#{~"tenant" => ~"acme"}, ~"resource needs the atom tenant as a key, not a text"},
            {#{~"type" => ~"document"}, ~"resource needs the atom type as a key, not a text"},
            {Type#{"tenant" => ~"acme"}, ~"resource has a key that is not an atom"},
            {Type#{attributes => undefined}, ~"resource.attributes must be a map"},
            {Type#{attributes => #{a => ?BROKEN}}, ~"resource.attributes is not valid UTF-8"},
            {Type#{context => []}, ~"resource.context must be a map"},
            {Type#{context => #{a => ?BROKEN}}, ~"resource.context is not valid UTF-8"}
        ]
    ].

refuses_a_wrong_context_test_() ->
    [
        {Expected,
            ?_assertEqual(Expected, refused(fun() -> check(question(#{context => Context})) end))}
     || {Context, Expected} <- [
            {null, ~"context must be a map"},
            {undefined, ~"context must be a map"},
            {[], ~"context must be a map"},
            {~"a", ~"context must be a map"},
            {#{a => [?BROKEN]}, ~"context is not valid UTF-8"},
            {#{a => {1, 2}}, <<
                "context has a value that JSON does not have. ",
                "Use text as a binary, a number, a boolean, null, a list or a map"
            >>}
        ]
    ].

refuses_a_wrong_entry_and_names_its_place_test_() ->
    [
        {Expected,
            ?_assertEqual(
                Expected,
                refused(fun() -> permitio_decisions:checks(settings(#{}), [question(), Check]) end)
            )}
     || {Check, Expected} <- [
            {null, ~"checks[1] must be a map"},
            {#{user => ~"john", action => ~"read"}, ~"checks[1] needs the field resource"},
            {maps:remove(user, question()), ~"checks[1] needs the field user"},
            {maps:remove(action, question()), ~"checks[1] needs the field action"},
            {question(#{tenant => ~"acme"}), ~"checks[1] has no field tenant"},
            {#{~"user" => ~"john"}, ~"checks[1] needs the atom user as a key, not a text"},
            {question(#{user => ~""}), ~"checks[1].user is blank"},
            {question(#{action => ~""}), ~"checks[1].action is blank"},
            {question(#{resource => ~"a:"}), ~"checks[1].resource.key is blank"},
            {question(#{context => null}), ~"checks[1].context must be a map"}
        ]
    ].

refuses_wrong_options_test_() ->
    Function = ~"the option resource must be a function of one object",
    [
        {Title, ?_assertEqual(Expected, refused(Ask))}
     || {Title, Ask, Expected} <- [
            {"null", fun() -> permitio_decisions:own(null) end, ~"the options must be a map"},
            {"a list", fun() -> permitio_decisions:own([]) end, ~"the options must be a map"},
            {"a misspelled one", fun() -> permitio_decisions:own(#{contxt => #{}}) end,
                ~"the map of options has no field contxt"},
            {"a text as a key", fun() -> permitio_decisions:own(#{~"context" => #{}}) end,
                ~"the map of options needs the atom context as a key, not a text"},
            {"a filter without a function", fun() -> asker(#{resource => ~"document"}) end,
                Function},
            {"a filter with another function", fun() -> asker(#{resource => fun() -> a end}) end,
                Function},
            {"a misspelled one of a filter", fun() -> asker(#{resuorce => 1}) end,
                ~"the map of options has no field resuorce"},
            {"a wrong context of a filter", fun() -> asker(#{context => null}) end,
                ~"context must be a map"}
        ]
    ].

asker(Options) ->
    permitio_decisions:asker(~"john", ~"read", Options).

%% Leaving out a filter that a lookup did not find would return everything.
refuses_a_filter_without_a_key_test_() ->
    Problem = ~"must be a list with at least one text. Leave it out to ask for all",
    [
        {
            <<Name/binary, ": ", Expected/binary>>,
            ?_assertEqual(
                Expected,
                refused(fun() ->
                    permitio_decisions:permissions_query(settings(#{}), ~"john", #{Key => Values})
                end)
            )
        }
     || Key <- [tenants, resources, resource_types],
        Name <- [atom_to_binary(Key)],
        {Values, Expected} <- [
            {[], <<Name/binary, " ", Problem/binary>>},
            {null, <<Name/binary, " ", Problem/binary>>},
            {undefined, <<Name/binary, " ", Problem/binary>>},
            {~"acme", <<Name/binary, " ", Problem/binary>>},
            {[~"acme" | ~"b"], <<Name/binary, " ", Problem/binary>>},
            {[~"a", ~""], <<Name/binary, "[1] is blank">>},
            {[~" "], <<Name/binary, "[0] is blank">>},
            {[~"a", null], <<Name/binary, "[1] ", ?NOT_A_TEXT>>}
        ]
    ].

refuses_a_wrong_question_about_a_url_test_() ->
    Good = #{method => ~"GET", url => ~"https://a.example.com"},
    [
        {Expected,
            ?_assertEqual(
                Expected,
                refused(fun() ->
                    permitio_decisions:url_check(settings(#{}), {User, Request, Tenant}, #{})
                end)
            )}
     || {User, Request, Tenant, Expected} <- [
            {~"", Good, ~"acme", ~"user is blank"},
            {~"john", Good#{method := ~" "}, ~"acme", ~"method is blank"},
            {~"john", Good#{url := ~""}, ~"acme", ~"url is blank"},
            {~"john", Good#{url := null}, ~"acme", <<"url ", ?NOT_A_TEXT>>},
            {~"john", Good, ~"", ~"tenant is blank"},
            {~"john", Good, null, <<"tenant ", ?NOT_A_TEXT>>},
            {~"john", #{method => ~"GET"}, ~"acme", ~"the request needs the field url"},
            {~"john", #{url => ~"a"}, ~"acme", ~"the request needs the field method"},
            {~"john", Good#{urls => ~"a"}, ~"acme", ~"the request has no field urls"},
            {~"john", {~"GET", ~"a"}, ~"acme", ~"the request must be a map"}
        ]
    ].

%% Replies

reads_a_decision_only_from_its_field_test_() ->
    [
        {Text, ?_assertEqual(Expected, permitio_decisions:decision(~"allow", json(Text), ~""))}
     || {Text, Expected} <- [
            {~"{\"allow\":true}", true},
            {~"{\"allow\":false}", false},
            {~"{\"allow\":true,\"result\":false,\"debug\":{\"a\":[]}}", true},
            {~"{\"allow\":false,\"result\":true,\"query\":{\"allow\":true}}", false},
            {~"{\"allow\":true,\"debug\":null}", true}
        ]
    ].

refuses_a_reply_that_is_no_decision_test_() ->
    Expected = ~"the reply is no decision: its field allow is not true or false",
    [
        {Text,
            ?_assertEqual(
                Expected,
                unexpected(fun() -> permitio_decisions:decision(~"allow", json(Text), ~"") end)
            )}
     || Text <- no_decisions()
    ].

returns_bulk_decisions_in_order_test() ->
    Json = json(
        ~"{\"allow\":[{\"allow\":true,\"result\":false},{\"allow\":false},{\"allow\":true}]}"
    ),
    ?assertEqual([true, false, true], permitio_decisions:decisions(Json, 3)).

%% One bad entry fails the whole call.
refuses_a_bulk_reply_with_an_entry_that_is_no_decision_test_() ->
    Expected = ~"allow[1] is no decision: its field allow is not true or false",
    [
        {Text,
            ?_assertEqual(
                Expected,
                unexpected(fun() ->
                    permitio_decisions:decisions(
                        #{~"allow" => [#{~"allow" => true}, json(Text)]}, 2
                    )
                end)
            )}
     || Text <- no_decisions()
    ].

no_decisions() ->
    [
        ~"{}",
        ~"null",
        ~"true",
        ~"false",
        ~"\"true\"",
        ~"{\"allow\":null}",
        ~"{\"allow\":\"true\"}",
        ~"{\"allow\":\"false\"}",
        ~"{\"allow\":1}",
        ~"{\"allow\":0}",
        ~"{\"allow\":{\"allow\":true}}",
        ~"{\"allow\":[true]}",
        ~"{\"result\":true}",
        ~"{\"result\":{\"allow\":true}}",
        ~"{\"Allow\":true}",
        ~"{\"ALLOW\":false}",
        ~"{\"allow \":true}",
        ~"{\"allowed\":true}",
        ~"{\"decision\":true}",
        ~"[{\"allow\":true}]"
    ].

refuses_a_bulk_reply_without_a_list_test_() ->
    [
        {Text,
            ?_assertEqual(
                ~"the reply has no list of decisions in its field allow",
                unexpected(fun() -> permitio_decisions:decisions(json(Text), 1) end)
            )}
     || Text <- [
            ~"{}",
            ~"null",
            ~"true",
            ~"{\"allow\":true}",
            ~"{\"allow\":null}",
            ~"{\"allow\":{\"0\":{\"allow\":true}}}",
            ~"{\"result\":[{\"allow\":true}]}",
            ~"[{\"allow\":true}]"
        ]
    ].

refuses_another_number_of_decisions_test_() ->
    Hint = ~"If you run the PDP yourself, check its version and its logs",
    Allowed = #{~"allow" => true},
    [
        {Expected,
            ?_assertEqual(
                Expected,
                unexpected(fun() -> permitio_decisions:decisions(#{~"allow" => Items}, 2) end)
            )}
     || {Items, Expected} <- [
            {[], <<
                "the reply has 0 decisions for 2 checks. ",
                Hint/binary,
                ". A container older than 0.9.0 gives none until its policy is loaded"
            >>},
            {[Allowed], <<"the reply has 1 decisions for 2 checks. ", Hint/binary>>},
            {
                [Allowed, Allowed, Allowed],
                <<"the reply has 3 decisions for 2 checks. ", Hint/binary>>
            }
        ]
    ].

keeps_only_tenants_that_allow_test() ->
    Json = json(
        ~"""
        {"allowed_tenants": [
          {"allow": true, "tenant": {"key": "b", "attributes": {"tier": 1}}, "result": false},
          {"allow": false, "tenant": {"key": "denied", "attributes": {}}, "result": true},
          {"allow": true, "tenant": {"key": "a", "attributes": null}}
        ]}
        """
    ),
    ?assertEqual(
        [
            #{key => ~"b", attributes => #{~"tier" => 1}},
            #{key => ~"a", attributes => #{}}
        ],
        permitio_hidden:reveal(permitio_decisions:allowed_tenants(Json))
    ).

refuses_other_replies_for_all_tenants_test_() ->
    Entry = fun(Text) ->
        <<"{\"allowed_tenants\":[{\"allow\":true,\"tenant\":{\"key\":\"a\"}},", Text/binary, "]}">>
    end,
    NoList = ~"allowed_tenants is not a list",
    NoDecision = ~"allowed_tenants[1] is no decision: its field allow is not true or false",
    NoKey = ~"allowed_tenants[1].tenant has no key",
    [
        {Text,
            ?_assertEqual(
                Expected, unexpected(fun() -> permitio_decisions:allowed_tenants(json(Text)) end)
            )}
     || {Text, Expected} <- [
            {~"{}", NoList},
            {~"[]", NoList},
            {~"null", NoList},
            {~"{\"allowed_tenants\":null}", NoList},
            {~"{\"allowed_tenants\":{}}", NoList},
            {~"{\"allow\":true}", NoList},
            {Entry(~"null"), NoDecision},
            {Entry(~"{\"key\":\"a\"}"), NoDecision},
            {Entry(~"{\"tenant\":{\"key\":\"a\"}}"), NoDecision},
            {Entry(~"{\"allow\":null,\"tenant\":{\"key\":\"a\"}}"), NoDecision},
            {Entry(~"{\"allow\":\"true\",\"tenant\":{\"key\":\"a\"}}"), NoDecision},
            {Entry(~"{\"allow\":true}"), NoKey},
            {Entry(~"{\"allow\":true,\"tenant\":null}"), NoKey},
            {Entry(~"{\"allow\":true,\"tenant\":\"a\"}"), NoKey},
            {Entry(~"{\"allow\":true,\"tenant\":{}}"), NoKey},
            {Entry(~"{\"allow\":false}"), NoKey},
            {Entry(~"{\"allow\":false,\"tenant\":{}}"), NoKey},
            {
                Entry(~"{\"allow\":true,\"tenant\":{\"key\":\"a\",\"attributes\":[]}}"),
                ~"allowed_tenants[1].tenant.attributes is not a map"
            }
        ]
    ].

returns_the_tenants_of_a_user_in_order_test() ->
    Json = json(~"[{\"key\":\"b\",\"attributes\":{\"n\":null}},{\"key\":\"a\"}]"),
    ?assertEqual(
        [#{key => ~"b", attributes => #{~"n" => null}}, #{key => ~"a", attributes => #{}}],
        permitio_hidden:reveal(permitio_decisions:user_tenants(Json))
    ).

refuses_other_replies_for_the_tenants_of_a_user_test_() ->
    [
        {Text,
            ?_assertEqual(
                Expected, unexpected(fun() -> permitio_decisions:user_tenants(json(Text)) end)
            )}
     || {Text, Expected} <- [
            {~"{}", ~"the reply is not a list"},
            {~"null", ~"the reply is not a list"},
            {~"{\"tenants\":[]}", ~"the reply is not a list"},
            {~"[null]", ~"[0] has no key"},
            {~"[\"a\"]", ~"[0] has no key"},
            {~"[{\"key\":\"a\"},{}]", ~"[1] has no key"},
            {~"[{\"key\":1}]", ~"[0] has no key"},
            {~"[{\"key\":null,\"attributes\":{}}]", ~"[0] has no key"},
            {~"[{\"key\":\"a\",\"attributes\":[]}]", ~"[0].attributes is not a map"}
        ]
    ].

returns_permissions_by_object_test() ->
    Json = json(
        ~"""
        {"__tenant:default": {"tenant": {"key": "default", "attributes": {}},
           "permissions": ["document:read"], "roles": ["viewer"]},
         "document:budget": {"tenant": null,
           "resource": {"type": "document", "key": "budget", "attributes": {"x": 1}, "new": 1},
           "permissions": [], "roles": null}}
        """
    ),
    ?assertEqual(
        #{
            ~"__tenant:default" => #{
                tenant => #{key => ~"default", attributes => #{}},
                resource => null,
                permissions => [~"document:read"],
                roles => [~"viewer"]
            },
            ~"document:budget" => #{
                tenant => null,
                resource => #{type => ~"document", key => ~"budget", attributes => #{~"x" => 1}},
                permissions => [],
                roles => []
            }
        },
        permitio_hidden:reveal(permitio_decisions:permissions(Json))
    ).

refuses_other_replies_for_permissions_test_() ->
    Entry = fun(More) -> <<"{\"a\":{\"permissions\":[]", More/binary, "}}">> end,
    [
        {Text,
            ?_assertEqual(
                Expected, unexpected(fun() -> permitio_decisions:permissions(json(Text)) end)
            )}
     || {Text, Expected} <- [
            {~"[]", ~"the reply is not a map"},
            {~"null", ~"the reply is not a map"},
            {~"{\"a\":null}", ~"an entry has no permissions"},
            {~"{\"a\":[]}", ~"an entry has no permissions"},
            {~"{\"a\":{}}", ~"an entry has no permissions"},
            {~"{\"permissions\":{\"a\":{\"permissions\":[]}}}", ~"an entry has no permissions"},
            {~"{\"a\":{\"permissions\":null}}", ~"permissions is not a list"},
            {~"{\"a\":{\"permissions\":\"document:read\"}}", ~"permissions is not a list"},
            {~"{\"a\":{\"permissions\":[\"b\",1]}}", ~"permissions[1] is not text"},
            {~"{\"a\":{\"permissions\":[null]}}", ~"permissions[0] is not text"},
            {Entry(~",\"roles\":\"viewer\""), ~"roles is not a list"},
            {Entry(~",\"tenant\":{}"), ~"tenant has no key"},
            {Entry(~",\"tenant\":\"a\""), ~"tenant has no key"},
            {Entry(~",\"resource\":{\"key\":\"a\"}"), ~"resource has no type and key"},
            {Entry(~",\"resource\":{\"type\":\"a\"}"), ~"resource has no type and key"},
            {Entry(~",\"resource\":[]"), ~"resource has no type and key"},
            {
                Entry(~",\"resource\":{\"key\":\"a\",\"type\":\"b\",\"attributes\":1}"),
                ~"resource.attributes is not a map"
            }
        ]
    ].

%% A user without an assignment may not do it.
returns_the_users_who_have_an_assignment_test() ->
    Json = json(
        ~"""
        {"resource": "document:budget", "tenant": "acme", "users": {
          "john": [
            {"user": "john", "tenant": "acme", "resource": "__tenant:acme", "role": "editor"},
            {"user": "john", "tenant": "acme", "resource": "document:budget",
             "role": "document#viewer", "new": 1}],
          "nobody": []}}
        """
    ),
    ?assertEqual(
        #{
            resource => ~"document:budget",
            tenant => ~"acme",
            users => #{
                ~"john" => [
                    #{
                        user => ~"john",
                        tenant => ~"acme",
                        resource => ~"__tenant:acme",
                        role => ~"editor"
                    },
                    #{
                        user => ~"john",
                        tenant => ~"acme",
                        resource => ~"document:budget",
                        role => ~"document#viewer"
                    }
                ]
            }
        },
        permitio_decisions:authorized_users(Json)
    ).

refuses_other_replies_for_authorized_users_test_() ->
    Users = fun(Text) ->
        <<"{\"resource\":\"a:b\",\"tenant\":\"t\",\"users\":", Text/binary, "}">>
    end,
    Assignment = fun(Without) ->
        All = #{~"user" => ~"john", ~"tenant" => ~"t", ~"resource" => ~"a:b", ~"role" => ~"r"},
        Users(iolist_to_binary(json:encode(#{~"john" => [maps:remove(Without, All)]})))
    end,
    NoField = ~"the reply has no resource, tenant and users",
    [
        {Text,
            ?_assertEqual(
                Expected, unexpected(fun() -> permitio_decisions:authorized_users(json(Text)) end)
            )}
     || {Text, Expected} <- [
            {~"{}", NoField},
            {~"[]", NoField},
            {~"{\"resource\":\"a:b\",\"tenant\":\"t\"}", NoField},
            {~"{\"resource\":\"a:b\",\"users\":{}}", NoField},
            {~"{\"tenant\":\"t\",\"users\":{}}", NoField},
            {~"{\"resource\":1,\"tenant\":\"t\",\"users\":{}}", NoField},
            {Users(~"null"), NoField},
            {Users(~"[]"), NoField},
            {Users(~"{\"john\":null}"), ~"an entry of users is not a list"},
            {Users(~"{\"john\":{}}"), ~"an entry of users is not a list"},
            {Users(~"{\"john\":[null]}"), ~"an assignment is not a map"},
            {Users(~"{\"john\":[{}]}"), ~"an assignment has no user"},
            {Assignment(~"user"), ~"an assignment has no user"},
            {Assignment(~"tenant"), ~"an assignment has no tenant"},
            {Assignment(~"resource"), ~"an assignment has no resource"},
            {Assignment(~"role"), ~"an assignment has no role"}
        ]
    ].

reads_a_local_role_assignment_test_() ->
    Json = #{~"user" => ~"john", ~"role" => ~"viewer", ~"tenant" => ~"acme"},
    Read = #{user => ~"john", role => ~"viewer", tenant => ~"acme", resource_instance => null},
    Instance = ~"resource_instance",
    [
        ?_assertEqual(Read, permitio_decisions:local_role_assignment(Json)),
        ?_assertEqual(Read, permitio_decisions:local_role_assignment(Json#{Instance => null})),
        ?_assertEqual(
            Read#{resource_instance := ~"document:budget"},
            permitio_decisions:local_role_assignment(Json#{Instance => ~"document:budget"})
        ),
        [
            {Expected,
                ?_assertEqual(
                    Expected,
                    unexpected(fun() -> permitio_decisions:local_role_assignment(Wrong) end)
                )}
         || {Wrong, Expected} <- [
                {null, ~"an assignment is not a map"},
                {maps:remove(~"user", Json), ~"an assignment has no user"},
                {Json#{~"role" := null}, ~"an assignment has no role"},
                {Json#{Instance => 1}, ~"resource_instance is not text"}
            ]
        ]
    ].

%% A decision of a reply is hidden from prints with everything that can be personal.
hides_attributes_test() ->
    Json = json(~"[{\"key\":\"a\",\"attributes\":{\"owner\":\"ann@example.com\"}}]"),
    Printed = lists:flatten(io_lib:format("~p", [permitio_decisions:user_tenants(Json)])),
    ?assertEqual(nomatch, string:find(Printed, "ann@example.com")).

%% Helpers

settings(Options) ->
    {Settings, _, _} = permitio_config:read(
        maps:merge(#{api_key => ~"permit_key_FAKE", api_url => ~"http://localhost:1"}, Options)
    ),
    Settings.

check(Check) ->
    check(settings(#{}), Check).

check(Settings, Check) ->
    permitio_decisions:check(Settings, Check, ~"", one_tenant).

resource(Resource) ->
    permitio_decisions:resource(settings(#{}), Resource, ~"resource", one_tenant).

json(Text) ->
    {ok, Json} = permitio_json:decode(Text),
    Json.

refused(Fun) ->
    thrown(invalid_argument, Fun).

unexpected(Fun) ->
    thrown(unexpected_response, Fun).

thrown(Kind, Fun) ->
    try Fun() of
        Result -> {not_refused, Result}
    catch
        throw:{Kind, Text} -> Text
    end.

%% The question, with these changes.
question(Changes) ->
    maps:merge(question(), Changes).

question() ->
    #{user => ~"john", action => ~"read", resource => ~"document:budget"}.

sent(Changes) ->
    maps:merge(sent(), Changes).

sent() ->
    #{
        ~"user" => #{~"key" => ~"john"},
        ~"action" => ~"read",
        ~"resource" => #{
            ~"type" => ~"document",
            ~"key" => ~"budget",
            ~"tenant" => ~"default",
            ~"context" => #{~"tenant" => ~"default"}
        }
    }.
