-module(permitio_authzen_tests).
-moduledoc false.
-include_lib("eunit/include/eunit.hrl").

-define(NOT_A_TEXT, "must be text as a binary, such as ~\"alice\"").
%% Not valid UTF-8.
-define(BROKEN, <<"fin", 16#ED, 16#A0, 16#80>>).

%% Metadata

returns_the_addresses_test() ->
    Metadata = #{
        policy_decision_point => ~"http://pdp",
        access_evaluation_endpoint => ~"http://pdp/1",
        access_evaluations_endpoint => ~"http://pdp/2",
        search_subject_endpoint => ~"http://pdp/3",
        search_resource_endpoint => ~"http://pdp/4",
        search_action_endpoint => ~"http://pdp/5"
    },
    ?assertEqual(
        {{ok, Metadata}, [{~"GET", ~"/.well-known/authzen-configuration", none}]},
        ask([{reply, 200, Metadata#{added => [1]}}], fun permitio_authzen:metadata/1)
    ).

refuses_other_metadata_test_() ->
    [
        ?_assertMatch(
            {{error, #{kind := unexpected_response, operation := ~"authzen_metadata"}}, [_]},
            ask([{reply, 200, Json}], fun permitio_authzen:metadata/1)
        )
     || Json <- [#{}, [], null, #{policy_decision_point => ~"http://pdp"}]
    ].

%% Evaluations

asks_one_question_test_() ->
    Asked = (question())#{
        subject := #{type => ~"user", id => ~"john", properties => #{email => ~"j@example.com"}},
        action := ~"a/b",
        resource := #{
            type => ~"document",
            id => ~"budget",
            tenant => ~"acme",
            properties => permitio_hidden:wrap(#{~"title" => ~"Budget"})
        },
        context => #{ip => ~"::1", o => #{b => 2}}
    },
    [
        ?_assertEqual(
            {{ok, #{decision => true, context => #{~"reason" => ~"role"}}}, [
                {~"POST", ~"/access/v1/evaluation", sent()}
            ]},
            ask(
                [{reply, 200, #{decision => true, context => #{reason => ~"role"}}}],
                fun(Client) -> permitio_authzen:evaluation(Client, question()) end
            )
        ),
        ?_assertEqual(
            {{ok, #{decision => false, context => null}}, [
                {~"POST", ~"/access/v1/evaluation", #{
                    ~"subject" => #{
                        ~"type" => ~"user",
                        ~"id" => ~"john",
                        ~"properties" => #{~"email" => ~"j@example.com"}
                    },
                    ~"action" => #{~"name" => ~"a/b"},
                    ~"resource" => #{
                        ~"type" => ~"document",
                        ~"id" => ~"budget",
                        ~"properties" => #{~"tenant" => ~"acme", ~"title" => ~"Budget"}
                    },
                    ~"context" => #{~"ip" => ~"::1", ~"o" => #{~"a" => 1, ~"b" => 2}}
                }}
            ]},
            ask(
                #{context => #{ip => ~"-", o => #{a => 1}}},
                [{reply, 200, #{decision => false}}],
                fun(Client) -> permitio_authzen:evaluation(Client, Asked) end
            )
        )
    ].

%% Such as the email of a user, if that is the key. An error of the PDP can repeat it.
takes_a_hidden_value_as_the_id_of_the_subject_test_() ->
    Subject = #{type => ~"user", id => permitio_hidden:wrap(~"ann@example.com")},
    Refusal = {reply, 422, #{message => ~"no user ann@example.com"}},
    Evaluation = (question())#{subject := Subject},
    [
        {Name, fun() ->
            {{ok, _}, [{_, _, Body}]} = ask([{reply, 200, Reply}], Call),
            [Question] = maps:get(~"evaluations", Body, [Body]),
            ?assertMatch(#{~"subject" := #{~"id" := ~"ann@example.com"}}, Question),
            {{error, Error}, [_]} = ask([Refusal], Call),
            ?assertMatch(#{kind := validation, detail := ~"no user [REDACTED]"}, Error),
            ?assertEqual(nomatch, string:find(io_lib:format("~tp", [Error]), "ann@"))
        end}
     || {Name, Reply, Call} <- [
            {"evaluation", #{decision => true}, fun(Client) ->
                permitio_authzen:evaluation(Client, Evaluation)
            end},
            {"evaluations", #{evaluations => [#{decision => true}]}, fun(Client) ->
                permitio_authzen:evaluations(Client, [Evaluation])
            end},
            {"search_resources", #{results => []}, fun(Client) ->
                permitio_authzen:search_resources(Client, Subject, ~"read", ~"document")
            end},
            {"search_actions", #{results => []}, fun(Client) ->
                permitio_authzen:search_actions(Client, Subject, #{type => ~"document"})
            end}
        ]
    ].

%% The answer would be for the default tenant, and nobody asked about that.
never_adds_the_default_tenant_test() ->
    {{ok, _}, [{_, _, Body}]} = ask(
        #{default_tenant => ~"acme"}, [{reply, 200, #{decision => true}}], fun(Client) ->
            permitio_authzen:evaluation(Client, question())
        end
    ),
    ?assertEqual(sent(), Body).

leaves_out_empty_maps_test() ->
    #{subject := Subject, resource := Resource} = question(),
    Empty = #{properties => #{}},
    Asked = #{
        subject => maps:merge(Subject, Empty),
        action => ~"read",
        resource => maps:merge(Resource, Empty),
        context => #{}
    },
    {{ok, _}, [{_, _, Body}]} = ask([{reply, 200, #{decision => true}}], fun(Client) ->
        permitio_authzen:evaluation(Client, Asked)
    end),
    ?assertEqual(sent(), Body).

refuses_a_reply_that_is_no_decision_test_() ->
    [
        {Text, [
            ?_assertMatch(
                {{error, #{kind := unexpected_response, operation := ~"authzen_evaluation"}}, [_]},
                ask([{reply, 200, [], Text}], fun(Client) ->
                    permitio_authzen:evaluation(Client, question())
                end)
            ),
            ?_assertMatch(
                {{error, #{kind := unexpected_response, operation := ~"authzen_evaluations"}}, [_]},
                ask([{reply, 200, [], [~"{\"evaluations\":[", Text, ~"]}"]}], fun(Client) ->
                    permitio_authzen:evaluations(Client, [question()])
                end)
            )
        ]}
     || Text <- [
            ~"",
            ~"{}",
            ~"null",
            ~"true",
            ~"{\"decision\":null}",
            ~"{\"decision\":\"true\"}",
            ~"{\"decision\":1}",
            ~"{\"decision\":[true]}",
            ~"{\"Decision\":true}",
            ~"{\"allow\":true}",
            ~"{\"context\":{\"decision\":true}}",
            ~"{\"decision\":false,\"decision\":true}",
            ~"{\"decision\":true,\"context\":[]}",
            ~"[{\"decision\":true}]"
        ]
    ].

asks_several_questions_with_one_request_test() ->
    ?assertEqual(
        {
            {ok, [
                #{decision => false, context => null},
                #{decision => true, context => #{~"a" => 1}}
            ]},
            [
                {~"POST", ~"/access/v1/evaluations", #{
                    ~"evaluations" => [
                        sent(),
                        (sent())#{
                            ~"action" := #{~"name" => ~"edit"}, ~"context" => #{~"ip" => ~"::1"}
                        }
                    ]
                }}
            ]
        },
        ask(
            [
                {reply, 200, #{
                    evaluations => [#{decision => false}, #{decision => true, context => #{a => 1}}]
                }}
            ],
            fun(Client) ->
                permitio_authzen:evaluations(Client, [
                    question(), (question())#{action := ~"edit", context => #{ip => ~"::1"}}
                ])
            end
        )
    ).

refuses_decisions_that_do_not_match_the_questions_test_() ->
    [
        {Text,
            ?_test(begin
                {{error, Error}, [_]} = ask([{reply, 200, [], Text}], fun(Client) ->
                    permitio_authzen:evaluations(Client, [question(), question()])
                end),
                ?assertMatch(#{kind := unexpected_response}, Error),
                ?assertNotEqual(nomatch, string:find(map_get(message, Error), Says))
            end)}
     || {Text, Says} <- [
            {~"{}", ~"has no list of decisions in its field evaluations"},
            {~"{\"decision\":true}", ~"has no list of decisions in its field evaluations"},
            {~"{\"evaluations\":null}", ~"has no list of decisions in its field evaluations"},
            {~"{\"evaluations\":[]}", ~"has 0 decisions for 2 questions"},
            {~"{\"evaluations\":[{\"decision\":true}]}", ~"has 1 decisions for 2 questions"},
            {~"{\"evaluations\":[{\"decision\":true},null]}", ~"evaluations[1] is no decision"},
            {
                <<"{\"evaluations\":",
                    "[{\"decision\":true},{\"decision\":true},{\"decision\":true}]}">>,
                ~"has 3 decisions for 2 questions"
            }
        ]
    ].

no_questions_need_no_request_test_() ->
    [
        ?_assertEqual(
            {{ok, []}, []}, ask([], fun(Client) -> permitio_authzen:evaluations(Client, []) end)
        ),
        ?_test(
            permitio_fixture:run([], fun(Client, _) ->
                ok = permitio:stop(Client),
                ?assertMatch(
                    {error, #{kind := closed, operation := ~"authzen_evaluations"}},
                    permitio_authzen:evaluations(Client, [])
                )
            end)
        )
    ].

%% Searches

finds_subjects_test() ->
    Reply = #{
        results => [
            #{type => ~"user", id => ~"b", properties => #{x => 1}},
            #{type => ~"user", id => ~"a", new => 1}
        ],
        page => #{}
    },
    ?assertEqual(
        {
            {ok, [
                #{type => ~"user", id => ~"b", properties => #{~"x" => 1}},
                #{type => ~"user", id => ~"a", properties => #{}}
            ]},
            [
                {~"POST", ~"/access/v1/search/subject", #{
                    ~"subject" => #{~"type" => ~"user"},
                    ~"action" => #{~"name" => ~"read"},
                    ~"resource" => #{
                        ~"type" => ~"document",
                        ~"id" => ~"budget",
                        ~"properties" => #{~"tenant" => ~"acme"}
                    },
                    ~"context" => #{~"ip" => ~"::1"}
                }}
            ]
        },
        ask([{reply, 200, Reply}], fun(Client) ->
            Resource = #{type => ~"document", id => ~"budget", tenant => ~"acme"},
            Options = #{context => #{ip => ~"::1"}},
            permitio_authzen:search_subjects(Client, ~"user", ~"read", Resource, Options)
        end)
    ).

finds_resources_test() ->
    ?assertEqual(
        {{ok, [#{type => ~"document", id => ~"budget", properties => #{}}]}, [
            {~"POST", ~"/access/v1/search/resource", #{
                ~"subject" => #{~"type" => ~"user", ~"id" => ~"john"},
                ~"action" => #{~"name" => ~"read"},
                ~"resource" => #{~"type" => ~"document"}
            }}
        ]},
        ask(
            [{reply, 200, #{results => [#{type => ~"document", id => ~"budget"}], page => null}}],
            fun(Client) ->
                #{subject := John} = question(),
                permitio_authzen:search_resources(Client, John, ~"read", ~"document")
            end
        )
    ).

finds_actions_test() ->
    #{subject := John, resource := Budget} = question(),
    ?assertEqual(
        {{ok, [~"document:read", ~"document:edit"]}, [
            {~"POST", ~"/access/v1/search/action", maps:with([~"subject", ~"resource"], sent())}
        ]},
        ask(
            [
                {reply, 200, #{
                    results => [#{name => ~"document:read"}, #{name => ~"document:edit"}]
                }}
            ],
            fun(Client) -> permitio_authzen:search_actions(Client, John, Budget) end
        )
    ).

%% The PDP would take the attribute for the tenant of the question.
a_found_resource_has_no_property_tenant_test_() ->
    [
        ?_test(begin
            Stored = #{title => ~"Budget", ~"Tenant" => 1, tenant => Tenant, o => #{tenant => 1}},
            Kept = #{~"title" => ~"Budget", ~"Tenant" => 1, ~"o" => #{~"tenant" => 1}},
            Plan = [
                {reply, 200, #{
                    results => [#{type => ~"document", id => ~"budget", properties => Stored}]
                }},
                {reply, 200, #{decision => true}},
                {reply, 200, #{decision => true}}
            ],
            ok = permitio_fixture:run(Plan, fun(Client, Stub) ->
                #{subject := John} = Question = question(),
                {ok, [Found]} =
                    permitio_authzen:search_resources(Client, John, ~"read", ~"document"),
                #{properties := Properties} = Found,
                ?assertEqual(Kept, Properties()),
                {ok, _} = permitio_authzen:evaluation(Client, Question#{resource := Found}),
                {ok, _} = permitio_authzen:evaluation(Client, Question#{
                    resource := Found#{tenant => ~"acme"}
                }),
                ?assertMatch(
                    [
                        _,
                        {_, _, #{~"resource" := #{~"properties" := Kept}}},
                        {_, _, #{~"resource" := #{~"properties" := #{~"tenant" := ~"acme"}}}}
                    ],
                    permitio_fixture:sent(Stub)
                )
            end)
        end)
     || Tenant <- [~"globex", #{name => ~"globex"}, [~"globex"], 1, null]
    ].

%% Only the tenant of a resource is one of its properties, so for a user it is an attribute.
a_found_subject_keeps_the_property_tenant_test() ->
    Stored = #{~"tenant" => ~"globex", ~"team" => ~"x"},
    Plan = [
        {reply, 200, #{results => [#{type => ~"user", id => ~"john", properties => Stored}]}},
        {reply, 200, #{decision => true}}
    ],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        #{resource := Budget} = Question = question(),
        {ok, [#{properties := Properties} = Found]} =
            permitio_authzen:search_subjects(Client, ~"user", ~"read", Budget),
        ?assertEqual(Stored, Properties()),
        {ok, _} = permitio_authzen:evaluation(Client, Question#{subject := Found}),
        ?assertMatch(
            [_, {_, _, #{~"subject" := #{~"properties" := Stored}}}],
            permitio_fixture:sent(Stub)
        )
    end).

reads_every_page_of_a_search_test_() ->
    #{subject := John} = question(),
    Resource = #{type => ~"document", id => ~"budget", tenant => ~"acme"},
    InAcme = #{
        ~"type" => ~"document", ~"id" => ~"budget", ~"properties" => #{~"tenant" => ~"acme"}
    },
    Found = fun(Id) -> #{type => ~"user", id => Id, name => Id} end,
    [
        {Name,
            ?_test(begin
                Plan = [
                    {reply, 200, #{
                        results => [Found(~"a")], page => #{next_token => ~"t1", x => 1}
                    }},
                    {reply, 200, #{results => [], page => #{next_token => ~"t2"}}},
                    {reply, 200, #{results => [Found(~"c"), Found(~"b")], page => Last}}
                ],
                {{ok, Items}, Sent} = ask(Plan, Search),
                ?assertEqual([~"a", ~"c", ~"b"], [id(Item) || Item <- Items]),
                ?assertMatch(
                    [
                        #{~"resource" := InAcme},
                        #{~"resource" := InAcme, ~"page" := #{~"next_token" := ~"t1"}},
                        #{~"resource" := InAcme, ~"page" := #{~"next_token" := ~"t2"}}
                    ],
                    [Body || {_, _, Body} <- Sent]
                ),
                {_, _, First} = hd(Sent),
                ?assertNot(is_map_key(~"page", First))
            end)}
     || {Name, Search} <- [
            {"subjects", fun(Client) ->
                permitio_authzen:search_subjects(Client, ~"user", ~"read", Resource)
            end},
            {"actions", fun(Client) ->
                permitio_authzen:search_actions(Client, John, Resource)
            end}
        ],
        Last <- [#{next_token => ~""}, #{next_token => null}, #{}, null]
    ].

id(#{id := Id}) -> Id;
id(Name) -> Name.

%% A page that comes again would make the search endless.
refuses_a_next_page_that_it_read_before_test_() ->
    [
        ?_test(begin
            Plan = [
                {reply, 200, #{results => [], page => #{next_token => Token}}}
             || Token <- Tokens
            ],
            {{error, Error}, Sent} = ask(Plan, searches(~"actions")),
            ?assertMatch(#{kind := unexpected_response}, Error),
            ?assertNotEqual(
                nomatch, string:find(map_get(message, Error), "names a next page that it named")
            ),
            ?assertEqual(length(Tokens), length(Sent))
        end)
     || Tokens <- [[~"t", ~"t"], [~"t1", ~"t2", ~"t1"]]
    ].

one_time_limit_covers_every_page_test() ->
    Read = counters:new(1, []),
    TwentyPages = fun(_) ->
        ok = counters:add(Read, 1, 1),
        Page =
            case counters:get(Read, 1) of
                20 -> #{};
                Number -> #{next_token => integer_to_binary(Number)}
            end,
        [{stall, 100}, {reply, 200, #{results => [], page => Page}}]
    end,
    {{error, Error}, Sent} = ask(#{timeout => 500}, TwentyPages, searches(~"actions")),
    ?assertMatch(#{kind := timeout}, Error),
    ?assertNotEqual(nomatch, string:find(map_get(message, Error), "500 ms")),
    ?assert(length(Sent) < 10).

refuses_other_replies_to_a_search_test_() ->
    [
        {
            <<Name/binary, " ", Text/binary>>,
            ?_assertMatch(
                {{error, #{kind := unexpected_response}}, [_]},
                ask([{reply, 200, [], Text}], searches(Name))
            )
        }
     || Name <- [~"subjects", ~"resources", ~"actions"],
        Text <- [
            ~"{}",
            ~"[]",
            ~"null",
            ~"{\"results\":null}",
            ~"{\"results\":{}}",
            ~"{\"results\":[null]}",
            ~"{\"results\":[{}]}",
            ~"{\"results\":[{\"type\":\"document\"}]}",
            ~"{\"results\":[{\"id\":\"a\"}]}",
            ~"{\"results\":[{\"id\":1,\"type\":\"a\",\"name\":1}]}",
            ~"{\"results\":[{\"name\":null}]}",
            ~"{\"results\":[],\"page\":{\"next_token\":1}}",
            ~"{\"results\":[],\"page\":[]}"
        ]
    ].

refuses_properties_that_are_not_a_map_test_() ->
    [
        ?_assertMatch(
            {{error, #{kind := unexpected_response}}, [_]},
            ask(
                [{reply, 200, #{results => [#{type => ~"a", id => ~"b", properties => []}]}}],
                searches(Name)
            )
        )
     || Name <- [~"subjects", ~"resources"]
    ].

searches(~"subjects") ->
    fun(Client) ->
        permitio_authzen:search_subjects(Client, ~"user", ~"read", #{type => ~"document"})
    end;
searches(~"resources") ->
    fun(Client) ->
        John = #{type => ~"user", id => ~"john"},
        permitio_authzen:search_resources(Client, John, ~"read", ~"document")
    end;
searches(~"actions") ->
    fun(Client) ->
        #{subject := John, resource := Budget} = question(),
        permitio_authzen:search_actions(Client, John, Budget)
    end.

%% What is refused before a request is sent

refuses_a_wrong_question_without_a_request_test_() ->
    #{subject := John, resource := Budget} = Question = question(),
    Tenant = ~"resource.properties has a tenant. Use the field tenant",
    [
        {Expected, [
            ?_assertEqual(
                <<"authzen_evaluation: evaluation", Expected/binary>>,
                refused(fun(Client) -> permitio_authzen:evaluation(Client, Wrong) end)
            ),
            ?_assertEqual(
                <<"authzen_evaluations: evaluations[1]", Expected/binary>>,
                refused(fun(Client) ->
                    permitio_authzen:evaluations(Client, [Question, Wrong])
                end)
            )
        ]}
     || {Wrong, Expected} <- [
            {null, ~" must be a map"},
            {[], ~" must be a map"},
            {#{}, ~" needs the field subject"},
            {maps:remove(resource, Question), ~" needs the field resource"},
            {Question#{tenant => ~"acme"}, ~" has no field tenant"},
            {#{~"subject" => John}, ~" needs the atom subject as a key, not a text"},
            {Question#{action := ~" "}, ~".action is blank"},
            {Question#{action := read}, <<".action ", ?NOT_A_TEXT>>},
            {Question#{action := #{name => ~"read"}}, <<".action ", ?NOT_A_TEXT>>},
            {Question#{context => null}, ~".context must be a map"},
            {Question#{context => #{a => ?BROKEN}}, ~".context is not valid UTF-8"},
            {Question#{subject := ~"john"}, ~".subject must be a map"},
            {Question#{subject := #{type => ~"user"}}, ~".subject needs the field id"},
            {Question#{subject := John#{type := ~""}}, ~".subject.type is blank"},
            {Question#{subject := John#{id := ~" "}}, ~".subject.id is blank"},
            {Question#{subject := John#{id := 7}}, <<".subject.id ", ?NOT_A_TEXT>>},
            {Question#{subject := John#{key => ~"a"}}, ~".subject has no field key"},
            {Question#{subject := John#{properties => []}}, ~".subject.properties must be a map"},
            {Question#{resource := ~"document:budget"}, ~".resource must be a map"},
            {Question#{resource := #{id => ~"a"}}, ~".resource needs the field type"},
            {
                Question#{resource := Budget#{type := ~"document:budget"}},
                ~".resource.type has a colon. Give only the type"
            },
            {Question#{resource := Budget#{id := ~""}}, ~".resource.id is blank"},
            {Question#{resource := Budget#{id := null}}, <<".resource.id ", ?NOT_A_TEXT>>},
            {Question#{resource := Budget#{tenant => ~" "}}, ~".resource.tenant is blank"},
            {
                Question#{resource := Budget#{tenant => undefined}},
                <<".resource.tenant ", ?NOT_A_TEXT>>
            },
            {Question#{resource := Budget#{tennant => ~"a"}}, ~".resource has no field tennant"},
            {
                Question#{resource := Budget#{properties => null}},
                ~".resource.properties must be a map"
            },
            {
                Question#{resource := Budget#{properties => #{tenant => ~"acme"}}},
                <<".", Tenant/binary>>
            },
            {
                Question#{resource := Budget#{properties => #{~"tenant" => null}}},
                <<".", Tenant/binary>>
            },
            {
                Question#{
                    resource := Budget#{
                        tenant => ~"acme",
                        properties => permitio_hidden:wrap(#{~"tenant" => #{key => ~"b"}})
                    }
                },
                <<".", Tenant/binary>>
            }
        ]
    ].

refuses_a_wrong_search_without_a_request_test_() ->
    #{subject := John, resource := Budget} = question(),
    Subjects = fun(Type, Action, Resource, Options) ->
        fun(Client) ->
            permitio_authzen:search_subjects(Client, Type, Action, Resource, Options)
        end
    end,
    Resources = fun(Subject, Action, Type, Options) ->
        fun(Client) ->
            permitio_authzen:search_resources(Client, Subject, Action, Type, Options)
        end
    end,
    Actions = fun(Subject, Resource, Options) ->
        fun(Client) -> permitio_authzen:search_actions(Client, Subject, Resource, Options) end
    end,
    [
        {Expected, ?_assertEqual(Expected, refused(Search))}
     || {Search, Expected} <- [
            {
                Subjects(~" ", ~"read", Budget, #{}),
                ~"authzen_search_subjects: the subject type is blank"
            },
            {Subjects(~"user", ~"", Budget, #{}), ~"authzen_search_subjects: action is blank"},
            {
                Subjects(~"user", ~"read", #{}, #{}),
                ~"authzen_search_subjects: resource needs the field type"
            },
            {
                Subjects(~"user", ~"read", Budget, null),
                ~"authzen_search_subjects: the options must be a map"
            },
            {
                Subjects(~"user", ~"read", Budget, #{page => 1}),
                ~"authzen_search_subjects: the map of options has no field page"
            },
            {
                Resources(#{type => ~"user"}, ~"read", ~"document", #{}),
                ~"authzen_search_resources: subject needs the field id"
            },
            {Resources(John, ~" ", ~"document", #{}), ~"authzen_search_resources: action is blank"},
            {
                Resources(John, ~"read", ~"document:budget", #{}),
                ~"authzen_search_resources: the resource type has a colon. Give only the type"
            },
            {
                Resources(John, ~"read", undefined, #{}),
                <<"authzen_search_resources: the resource type ", ?NOT_A_TEXT>>
            },
            {
                Resources(John, ~"read", ~"document", #{context => 1}),
                ~"authzen_search_resources: context must be a map"
            },
            {Actions(~"john", Budget, #{}), ~"authzen_search_actions: subject must be a map"},
            {
                Actions(John, Budget#{id := ~""}, #{}),
                ~"authzen_search_actions: resource.id is blank"
            },
            {Actions(John, Budget, #{~"context" => #{}}), <<
                "authzen_search_actions: the map of options needs the atom context as a key, ",
                "not a text"
            >>}
        ]
    ].

refuses_a_list_of_questions_that_is_none_test_() ->
    [
        ?_assertEqual(
            ~"authzen_evaluations: the evaluations must be a list",
            refused(fun(Client) -> permitio_authzen:evaluations(Client, Wrong) end)
        )
     || Wrong <- [null, question(), [question() | question()]]
    ].

%% Helpers

question() ->
    #{
        subject => #{type => ~"user", id => ~"john"},
        action => ~"read",
        resource => #{type => ~"document", id => ~"budget"}
    }.

sent() ->
    #{
        ~"subject" => #{~"type" => ~"user", ~"id" => ~"john"},
        ~"action" => #{~"name" => ~"read"},
        ~"resource" => #{~"type" => ~"document", ~"id" => ~"budget"}
    }.

%% The result with every hidden value opened, and each request.
ask(Plan, Fun) ->
    ask(#{}, Plan, Fun).

ask(Options, Plan, Fun) ->
    ok = permitio_fixture:run(Options, Plan, fun(Client, Stub) ->
        Result =
            case Fun(Client) of
                {ok, Value} -> {ok, permitio:reveal(Value)};
                {error, Error} -> {error, Error}
            end,
        put(?FUNCTION_NAME, {Result, permitio_fixture:sent(Stub)})
    end),
    erase(?FUNCTION_NAME).

%% The message of a call that is refused before a request is sent.
refused(Fun) ->
    {{error, #{kind := invalid_argument, message := Message}}, []} = ask([], Fun),
    Message.
