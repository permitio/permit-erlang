-module(permitio_tests).
-moduledoc false.
-include_lib("eunit/include/eunit.hrl").

-define(NOT_A_TEXT, "must be text as a binary, such as ~\"alice\"").
-define(CONTAINER, "Only the PDP container serves this call. The cloud PDP does not").

%% What each call sends, and what it returns

asks_for_one_decision_test_() ->
    Body = body(~"alice", #{~"type" => ~"document", ~"key" => ~"report"}, ~"default"),
    [
        ?_assertEqual(
            {{ok, Decision}, [{~"POST", ~"/allowed", Body}]},
            ask([{reply, 200, #{allow => Decision}}], fun(Client) ->
                permitio:check(Client, ~"alice", ~"read", ~"document:report")
            end)
        )
     || Decision <- [true, false]
    ].

sends_the_whole_question_test() ->
    User = #{key => ~"alice", email => ~"a@example.com", attributes => #{level => 3}},
    Resource = #{
        type => ~"document",
        key => ~"report",
        tenant => ~"acme",
        attributes => #{secret => true},
        context => #{folder => ~"f"}
    },
    {Result, [{_, _, Body}]} = ask(
        #{context => #{region => ~"eu", o => #{a => 1}}},
        [{reply, 200, #{allow => true}}],
        fun(Client) ->
            permitio:check(Client, User, ~"read", Resource, #{
                context => #{ip => ~"::1", o => #{b => 2}}
            })
        end
    ),
    ?assertEqual({ok, true}, Result),
    ?assertEqual(
        #{
            ~"user" => #{
                ~"key" => ~"alice",
                ~"email" => ~"a@example.com",
                ~"attributes" => #{~"level" => 3}
            },
            ~"action" => ~"read",
            ~"resource" => #{
                ~"type" => ~"document",
                ~"key" => ~"report",
                ~"tenant" => ~"acme",
                ~"attributes" => #{~"secret" => true},
                ~"context" => #{~"folder" => ~"f", ~"tenant" => ~"acme"}
            },
            ~"context" => #{
                ~"region" => ~"eu", ~"ip" => ~"::1", ~"o" => #{~"a" => 1, ~"b" => 2}
            }
        },
        Body
    ).

takes_a_user_that_the_sdk_read_test() ->
    Read = #{
        key => ~"alice",
        email => permitio_hidden:wrap(~"a@example.com"),
        first_name => null,
        attributes => permitio_hidden:wrap(#{~"level" => 3})
    },
    Reply = {reply, 200, #{allow => true}},
    {{ok, true}, [{_, _, #{~"user" := User}}]} = ask([Reply], fun(Client) ->
        permitio:check(Client, Read, ~"read", ~"document")
    end),
    ?assertEqual(
        #{
            ~"key" => ~"alice",
            ~"email" => ~"a@example.com",
            ~"attributes" => #{~"level" => 3}
        },
        User
    ).

%% Such as the email of a user, if that is the key. An error of the PDP can repeat it.
takes_a_hidden_value_as_the_key_of_the_user_test_() ->
    Hidden = permitio_hidden:wrap(~"ann@example.com"),
    Url = #{method => ~"GET", url => ~"https://a.b"},
    Decisions = #{allow => [#{allow => true}]},
    Refusal =
        {reply, 422, #{
            message => ~"no user ann@example.com", additional_info => #{user => ~"ann@example.com"}
        }},
    [
        {Name, fun() ->
            Ask = fun(Client) -> Call(Client, User) end,
            {{ok, _}, [{_, _, Body}]} = ask([{reply, 200, Reply}], Ask),
            [#{~"user" := Sent}] = lists:flatten([Body]),
            ?assertEqual(#{~"key" => ~"ann@example.com"}, Sent),
            {{error, Error}, [_]} = ask([Refusal], Ask),
            ?assertMatch(#{kind := validation, detail := ~"no user [REDACTED]"}, Error),
            ?assertEqual(nomatch, string:find(io_lib:format("~tp", [Error]), "ann@"))
        end}
     || {Name, Reply, Call} <- [
            {"check", #{allow => true}, fun(Client, User) ->
                permitio:check(Client, User, ~"read", ~"document")
            end},
            {"bulk_check", Decisions, fun(Client, User) ->
                permitio:bulk_check(Client, [question(#{user => User})])
            end},
            {"filter_objects", Decisions, fun(Client, User) ->
                permitio:filter_objects(Client, User, ~"read", [~"document"])
            end},
            {"check_in_all_tenants", #{allowed_tenants => []}, fun(Client, User) ->
                permitio:check_in_all_tenants(Client, User, ~"read", ~"document")
            end},
            {"check_url", #{allow => true}, fun(Client, User) ->
                permitio:check_url(Client, User, Url, ~"acme")
            end},
            {"get_user_tenants", [], fun permitio:get_user_tenants/2},
            {"get_user_permissions", #{}, fun permitio:get_user_permissions/2}
        ],
        User <- [Hidden, #{key => Hidden}]
    ].

names_the_tenant_for_a_proxy_test_() ->
    Header = fun(Tenant, Ask) ->
        permitio_fixture:run([{reply, 200, #{allow => true}}], fun(Client, Stub) ->
            {ok, true} = Ask(Client, Tenant),
            ?assertEqual([proxy_name(Tenant)], permitio_fixture:header(Stub, ~"x-tenant-id"))
        end)
    end,
    Check = fun(Client, Tenant) ->
        permitio:check(Client, ~"a", ~"read", #{type => ~"document", tenant => Tenant})
    end,
    CheckUrl = fun(Client, Tenant) ->
        permitio:check_url(Client, ~"a", #{method => ~"GET", url => ~"https://a.b"}, Tenant)
    end,
    [
        {Tenant, [?_test(Header(Tenant, Check)), ?_test(Header(Tenant, CheckUrl))]}
     || Tenant <- [~"acme", ~"a b", ~"é"]
    ].

proxy_name(~"acme") -> ~"acme";
proxy_name(_) -> none.

only_a_check_of_one_tenant_names_it_for_a_proxy_test() ->
    Replies = [
        {reply, 200, #{allow => [#{allow => true}]}},
        {reply, 200, #{allowed_tenants => []}},
        {reply, 200, #{resource => ~"a", tenant => ~"b", users => #{}}}
    ],
    permitio_fixture:run(Replies, fun(Client, Stub) ->
        {ok, [true]} = permitio:bulk_check(Client, [question(#{})]),
        {ok, []} = permitio:check_in_all_tenants(Client, ~"a", ~"read", ~"document"),
        {ok, _} = permitio:get_authorized_users(Client, ~"read", ~"document"),
        ?assertEqual([none, none, none], permitio_fixture:header(Stub, ~"x-tenant-id"))
    end).

asks_for_several_decisions_with_one_request_test() ->
    Checks = [
        question(#{}),
        question(#{resource => #{type => ~"folder", tenant => ~"acme"}}),
        question(#{user => ~"bob"})
    ],
    Document = #{~"type" => ~"document", ~"key" => ~"report"},
    ?assertEqual(
        {{ok, [true, false, true]}, [
            {~"POST", ~"/allowed/bulk", [
                body(~"alice", Document, ~"default"),
                body(~"alice", #{~"type" => ~"folder"}, ~"acme"),
                body(~"bob", Document, ~"default")
            ]}
        ]},
        ask([{reply, 200, #{allow => [#{allow => A} || A <- [true, false, true]]}}], fun(Client) ->
            permitio:bulk_check(Client, Checks)
        end)
    ).

finds_the_tenants_that_allow_it_test() ->
    Reply = #{
        allowed_tenants => [
            #{allow => true, tenant => #{key => ~"b", attributes => #{tier => 1}}},
            #{allow => false, tenant => #{key => ~"no", attributes => #{}}},
            #{allow => true, tenant => #{key => ~"a", attributes => #{}}}
        ]
    },
    Ask = fun(Client) ->
        permitio:check_in_all_tenants(Client, ~"alice", ~"read", ~"document", #{
            context => #{a => 1}
        })
    end,
    Sent = #{
        ~"user" => #{~"key" => ~"alice"},
        ~"action" => ~"read",
        ~"resource" => #{~"type" => ~"document", ~"tenant" => ~"default"},
        ~"context" => #{~"a" => 1}
    },
    ?assertEqual(
        {
            {ok, [
                #{key => ~"b", attributes => #{~"tier" => 1}}, #{key => ~"a", attributes => #{}}
            ]},
            [{~"POST", ~"/allowed/all-tenants", Sent}]
        },
        ask([{reply, 200, Reply}], Ask)
    ),
    %% It needs no tenant.
    ?assertEqual(
        {{ok, []}, [
            {~"POST", ~"/allowed/all-tenants", Sent#{~"resource" := #{~"type" => ~"document"}}}
        ]},
        ask(#{default_tenant => none}, [{reply, 200, #{allowed_tenants => []}}], Ask)
    ).

asks_about_a_url_test_() ->
    Request = #{method => ~"GET", url => ~"https://app.example.com/a?b=c"},
    Sent = #{
        ~"user" => #{~"key" => ~"alice"},
        ~"http_method" => ~"GET",
        ~"url" => ~"https://app.example.com/a?b=c",
        ~"tenant" => ~"acme"
    },
    [
        ?_assertEqual(
            {{ok, Decision}, [{~"POST", ~"/allowed_url", maps:merge(Sent, More)}]},
            ask([{reply, 200, #{allow => Decision}}], Ask)
        )
     || {Decision, More, Ask} <- [
            {true, #{}, fun(Client) ->
                permitio:check_url(Client, ~"alice", Request, ~"acme")
            end},
            {false, #{~"context" => #{~"a" => 1}}, fun(Client) ->
                Options = #{context => #{a => 1}},
                permitio:check_url(Client, #{key => ~"alice"}, Request, ~"acme", Options)
            end}
        ]
    ].

returns_the_tenants_of_a_user_test_() ->
    Reply = [#{key => ~"b", attributes => #{}}, #{key => ~"a", attributes => #{tier => 1}}],
    Tenants = [#{key => ~"b", attributes => #{}}, #{key => ~"a", attributes => #{~"tier" => 1}}],
    User = #{~"user" => #{~"key" => ~"alice"}},
    [
        ?_assertEqual(
            {{ok, Tenants}, [{~"POST", ~"/user-tenants", User}]},
            ask([{reply, 200, Reply}], fun(Client) ->
                permitio:get_user_tenants(Client, ~"alice")
            end)
        ),
        ?_assertEqual(
            {{ok, []}, [{~"POST", ~"/user-tenants", User#{~"context" => #{~"a" => 1}}}]},
            ask([{reply, 200, []}], fun(Client) ->
                permitio:get_user_tenants(Client, ~"alice", #{context => #{a => 1}})
            end)
        )
    ].

returns_the_permissions_of_a_user_test_() ->
    Reply = #{
        ~"document:report" => #{
            permissions => [~"document:read"],
            resource => #{type => ~"document", key => ~"report", attributes => #{a => 1}}
        }
    },
    Options = #{
        tenants => [~"acme"],
        resources => [~"document:report"],
        resource_types => [~"document"],
        context => #{enable_abac_user_permissions => true}
    },
    User = #{~"user" => #{~"key" => ~"alice"}},
    [
        ?_assertEqual(
            {{ok, #{}}, [{~"POST", ~"/user-permissions", User}]},
            ask([{reply, 200, #{}}], fun(Client) ->
                permitio:get_user_permissions(Client, ~"alice")
            end)
        ),
        ?_assertEqual(
            {
                {ok, #{
                    ~"document:report" => #{
                        permissions => [~"document:read"],
                        roles => [],
                        tenant => null,
                        resource => #{
                            type => ~"document", key => ~"report", attributes => #{~"a" => 1}
                        }
                    }
                }},
                [
                    {~"POST", ~"/user-permissions", User#{
                        ~"tenants" => [~"acme"],
                        ~"resources" => [~"document:report"],
                        ~"resource_types" => [~"document"],
                        ~"context" => #{~"enable_abac_user_permissions" => true}
                    }}
                ]
            },
            ask([{reply, 200, Reply}], fun(Client) ->
                permitio:get_user_permissions(Client, ~"alice", Options)
            end)
        )
    ].

returns_the_users_who_may_do_it_test_() ->
    Assignment = #{user => ~"alice", tenant => ~"acme", resource => ~"__tenant:acme", role => ~"r"},
    Found = #{
        resource => ~"document:report", tenant => ~"acme", users => #{~"alice" => [Assignment]}
    },
    Sent = #{
        ~"action" => ~"read",
        ~"resource" => #{
            ~"type" => ~"document",
            ~"key" => ~"report",
            ~"tenant" => ~"acme",
            ~"context" => #{~"tenant" => ~"acme"}
        }
    },
    Reply = Found#{users := #{~"alice" => [Assignment], ~"nobody" => []}},
    Resource = #{type => ~"document", key => ~"report", tenant => ~"acme"},
    [
        ?_assertEqual(
            {{ok, Found}, [{~"POST", ~"/authorized_users", maps:merge(Sent, More)}]},
            ask([{reply, 200, Reply}], Ask)
        )
     || {More, Ask} <- [
            {#{}, fun(Client) -> permitio:get_authorized_users(Client, ~"read", Resource) end},
            {#{~"context" => #{~"a" => 1}}, fun(Client) ->
                permitio:get_authorized_users(Client, ~"read", Resource, #{context => #{a => 1}})
            end}
        ]
    ].

returns_a_page_of_the_local_role_assignments_test_() ->
    Item = #{user => ~"alice", role => ~"viewer", tenant => ~"acme"},
    Read = Item#{resource_instance => null},
    Path = ~"/local/role_assignments",
    Options = #{
        user => ~"a b",
        role => ~"viewer",
        tenant => ~"acme",
        resource => ~"document",
        resource_instance => ~"document:report",
        page => 2,
        per_page => 5
    },
    Query = <<
        "?user=a%20b&role=viewer&tenant=acme&resource=document",
        "&resource_instance=document%3Areport&page=2&per_page=5"
    >>,
    [
        ?_assertEqual(
            {{ok, #{items => [Read], total_count => null, page_count => null}}, [
                {~"GET", <<Path/binary, "?page=1">>, none}
            ]},
            ask([{reply, 200, [Item]}], fun permitio:get_local_role_assignments/1)
        ),
        ?_assertEqual(
            {{ok, #{items => [], total_count => 7, page_count => 2}}, [
                {~"GET", <<Path/binary, Query/binary>>, none}
            ]},
            ask([{reply, 200, #{data => [], total_count => 7, page_count => 2}}], fun(Client) ->
                permitio:get_local_role_assignments(Client, Options)
            end)
        ),
        ?_assertEqual(
            {{ok, [Read, Read#{role := ~"editor"}]}, [
                {~"GET", <<Path/binary, "?page=", Page, "&per_page=100">>, none}
             || Page <- [$1, $2, $3]
            ]},
            ask(
                [{reply, 200, Items} || Items <- [[Item], [Item#{role := ~"editor"}], []]],
                fun(Client) ->
                    permitio_pages:to_list(permitio:get_all_local_role_assignments(Client))
                end
            )
        ),
        ?_assertEqual(
            {{ok, []}, [{~"GET", <<Path/binary, "?role=viewer&page=3&per_page=2">>, none}]},
            ask([{reply, 200, []}], fun(Client) ->
                Filter = #{role => ~"viewer", page => 3, per_page => 2},
                permitio_pages:to_list(permitio:get_all_local_role_assignments(Client, Filter))
            end)
        )
    ].

%% filter_objects

keeps_the_allowed_objects_in_their_order_test() ->
    Reports = [{report, ~"3"}, {report, ~"1"}, {report, ~"2"}],
    ResourceOf = fun({report, Id}) -> #{type => ~"report", key => Id, tenant => ~"acme"} end,
    Options = #{resource => ResourceOf, context => #{a => 1}},
    ?assertEqual(
        {{ok, [{report, ~"3"}, {report, ~"2"}]}, [
            {~"POST", ~"/allowed/bulk", [
                (body(~"alice", #{~"type" => ~"report", ~"key" => Id}, ~"acme"))#{
                    ~"context" => #{~"a" => 1}
                }
             || Id <- [~"3", ~"1", ~"2"]
            ]}
        ]},
        ask([{reply, 200, #{allow => [#{allow => A} || A <- [true, false, true]]}}], fun(Client) ->
            permitio:filter_objects(Client, ~"alice", ~"read", Reports, Options)
        end)
    ).

filters_resources_as_they_are_test() ->
    Objects = [~"document:a", #{type => ~"document", key => ~"b"}, ~"document:c"],
    ?assertMatch(
        {{ok, [#{key := ~"b"}]}, [{~"POST", ~"/allowed/bulk", [_, _, _]}]},
        ask([{reply, 200, #{allow => [#{allow => A} || A <- [false, true, false]]}}], fun(Client) ->
            permitio:filter_objects(Client, ~"alice", ~"read", Objects)
        end)
    ).

%% The function is code of the caller, so its error is too, whatever it looks like.
a_crash_of_the_function_of_a_filter_is_the_callers_test_() ->
    Filter = fun(Function) ->
        ask([], fun(Client) ->
            Options = #{resource => Function},
            permitio:filter_objects(Client, ~"alice", ~"read", [a, b], Options)
        end)
    end,
    [
        ?_assertError(mine, Filter(fun(_) -> error(mine) end)),
        ?_assertExit(mine, Filter(fun(_) -> exit(mine) end)),
        ?_assertThrow(
            {invalid_argument, mine}, Filter(fun(_) -> throw({invalid_argument, mine}) end)
        ),
        ?_assertError(function_clause, Filter(fun(c) -> ~"document" end))
    ].

asks_the_function_of_a_filter_once_for_each_object_and_first_test() ->
    Self = self(),
    ok = permitio_fixture:run(
        [{reply, 200, #{allow => [#{allow => false}, #{allow => false}]}}],
        fun(Client, Stub) ->
            Function = fun(Object) ->
                ?assertEqual(Self, self()),
                ?assertEqual([], permitio_fixture:sent(Stub)),
                put(seen, [Object | get(seen)]),
                ~"document"
            end,
            Options = #{resource => Function},
            put(seen, []),
            {ok, []} = permitio:filter_objects(Client, ~"alice", ~"read", [a, b], Options),
            ?assertEqual([b, a], erase(seen))
        end
    ).

%% The code of the caller does not run for a call that is refused anyway.
does_not_ask_the_function_of_a_filter_if_something_else_is_wrong_test_() ->
    Function = fun(_) -> error(not_expected) end,
    [
        {Expected,
            ?_assertEqual(
                Expected,
                refused(fun(Client) ->
                    permitio:filter_objects(Client, User, Action, Objects, Options)
                end)
            )}
     || {User, Action, Objects, Options, Expected} <- [
            {~"", ~"read", [a], #{resource => Function}, ~"bulk_check: user is blank"},
            {~"a", ~"", [a], #{resource => Function}, ~"bulk_check: action is blank"},
            {~"a", ~"read", a, #{resource => Function}, ~"bulk_check: the objects must be a list"},
            {
                ~"a",
                ~"read",
                [a | b],
                #{resource => Function},
                ~"bulk_check: the objects must be a list"
            },
            {
                ~"a",
                ~"read",
                [a],
                #{resource => Function, context => null},
                ~"bulk_check: context must be a map"
            }
        ]
    ].

%% Calls without a request

an_empty_list_needs_no_request_test_() ->
    Function = fun(_) -> error(not_expected) end,
    [
        {Name, ?_assertEqual({{ok, []}, []}, ask(#{default_tenant => none}, [], Ask))}
     || {Name, Ask} <- [
            {"bulk_check", fun(Client) -> permitio:bulk_check(Client, []) end},
            {"filter_objects", fun(Client) ->
                permitio:filter_objects(Client, ~"alice", ~"read", [])
            end},
            {"filter_objects with options", fun(Client) ->
                Options = #{resource => Function, context => #{a => 1}},
                permitio:filter_objects(Client, ~"alice", ~"read", [], Options)
            end}
        ]
    ].

%% A mistake shows on the first day, and not with the first object.
an_empty_filter_still_refuses_what_is_wrong_test_() ->
    [
        {Expected,
            ?_assertEqual(
                Expected,
                refused(fun(Client) ->
                    permitio:filter_objects(Client, User, Action, [], Options)
                end)
            )}
     || {User, Action, Options, Expected} <- [
            {~" ", ~"read", #{}, ~"bulk_check: user is blank"},
            {#{}, ~"read", #{}, ~"bulk_check: user needs the field key"},
            {~"a", read, #{}, ~"bulk_check: action must be text as a binary, such as ~\"alice\""},
            {
                ~"a",
                ~"read",
                #{resuorce => 1},
                ~"bulk_check: the map of options has no field resuorce"
            },
            {
                ~"a",
                ~"read",
                #{resource => ~"document"},
                ~"bulk_check: the option resource must be a function of one object"
            },
            {~"a", ~"read", #{context => []}, ~"bulk_check: context must be a map"},
            {~"a", ~"read", null, ~"bulk_check: the options must be a map"}
        ]
    ].

a_stopped_client_is_an_error_also_without_a_request_test_() ->
    [
        {Name,
            ?_test(
                permitio_fixture:run([], fun(Client, _) ->
                    ok = permitio:stop(Client),
                    ?assertMatch({error, #{kind := closed}}, Ask(Client))
                end)
            )}
     || {Name, Ask} <- [
            {"check", fun(Client) -> permitio:check(Client, ~"a", ~"read", ~"document") end},
            {"bulk_check", fun(Client) -> permitio:bulk_check(Client, []) end},
            {"filter_objects", fun(Client) ->
                permitio:filter_objects(Client, ~"a", ~"read", [])
            end}
        ]
    ].

%% What each call refuses. An example of each rule for each call that has it.

refuses_a_wrong_question_without_a_request_test_() ->
    Document = #{type => ~"document"},
    Url = #{method => ~"GET", url => ~"https://a.b"},
    [
        {Expected, ?_assertEqual(Expected, refused(Ask))}
     || {Ask, Expected} <- [
            {
                fun(C) -> permitio:check(C, #{key => ~"a", mail => 1}, ~"read", ~"document") end,
                ~"check: user has no field mail"
            },
            {fun(C) -> permitio:check(C, ~"", ~"read", ~"document") end, ~"check: user is blank"},
            {
                fun(C) -> permitio:check(C, null, ~"read", ~"document") end,
                ~"check: user must be text as a binary, such as ~\"alice\", or a map with a key"
            },
            {
                fun(C) -> permitio:check(C, #{key => undefined}, ~"read", ~"document") end,
                <<"check: user.key ", ?NOT_A_TEXT>>
            },
            {fun(C) -> permitio:check(C, ~"a", ~" ", ~"document") end, ~"check: action is blank"},
            {
                fun(C) -> permitio:check(C, ~"a", undefined, ~"document") end,
                <<"check: action ", ?NOT_A_TEXT>>
            },
            {
                fun(C) -> permitio:check(C, ~"a", ~"read", Document#{tennant => ~"acme"}) end,
                ~"check: resource has no field tennant"
            },
            {
                fun(C) -> permitio:check(C, ~"a", ~"read", Document#{~"tenant" => ~"acme"}) end,
                ~"check: resource needs the atom tenant as a key, not a text"
            },
            {
                fun(C) -> permitio:check(C, ~"a", ~"read", Document#{tenant => null}) end,
                <<"check: resource.tenant ", ?NOT_A_TEXT>>
            },
            {
                fun(C) -> permitio:check(C, ~"a", ~"read", ~"document:") end,
                ~"check: resource.key is blank"
            },
            {
                fun(C) -> permitio:check(C, ~"a", ~"read", Document#{type := ~"a:b"}) end,
                ~"check: resource.type has a colon. Give only the type"
            },
            {
                fun(C) -> permitio:check(C, ~"a", ~"read", ~"document", #{ip => ~"::1"}) end,
                ~"check: the map of options has no field ip"
            },
            {
                fun(C) -> permitio:check(C, ~"a", ~"read", ~"document", [{context, #{}}]) end,
                ~"check: the options must be a map"
            },
            {
                fun(C) -> permitio:check(C, ~"a", ~"read", ~"document", #{context => a}) end,
                ~"check: context must be a map"
            },
            {fun(C) -> permitio:bulk_check(C, null) end, ~"bulk_check: the checks must be a list"},
            {
                fun(C) -> permitio:bulk_check(C, [question(#{}) | question(#{})]) end,
                ~"bulk_check: the checks must be a list"
            },
            {
                fun(C) -> permitio:bulk_check(C, [question(#{}), question(#{tenant => ~"a"})]) end,
                ~"bulk_check: checks[1] has no field tenant"
            },
            {
                fun(C) -> permitio:bulk_check(C, [#{user => ~"a"}]) end,
                ~"bulk_check: checks[0] needs the field action"
            },
            {
                fun(C) -> permitio:filter_objects(C, ~"a", ~"read", [~"document", ~":b"]) end,
                ~"bulk_check: objects[1].type is blank"
            },
            {
                fun(C) ->
                    Options = #{resource => fun(_) -> undefined end},
                    permitio:filter_objects(C, ~"a", ~"read", [a], Options)
                end,
                <<
                    "bulk_check: objects[0] must be text as a binary, such as ",
                    "~\"document:report-7\", or a map with a type"
                >>
            },
            {
                fun(C) -> permitio:check_in_all_tenants(C, ~"a", ~"", ~"document") end,
                ~"check_in_all_tenants: action is blank"
            },
            {
                fun(C) -> permitio:check_in_all_tenants(C, ~"a", ~"read", #{}) end,
                ~"check_in_all_tenants: resource needs the field type"
            },
            {
                fun(C) -> permitio:check_in_all_tenants(C, ~"a", ~"read", ~"document", null) end,
                ~"check_in_all_tenants: the options must be a map"
            },
            {fun(C) -> permitio:check_url(C, ~"", Url, ~"acme") end, ~"check_url: user is blank"},
            {
                fun(C) -> permitio:check_url(C, ~"a", Url#{method := ~""}, ~"acme") end,
                ~"check_url: method is blank"
            },
            {
                fun(C) -> permitio:check_url(C, ~"a", Url#{url := null}, ~"acme") end,
                <<"check_url: url ", ?NOT_A_TEXT>>
            },
            {
                fun(C) -> permitio:check_url(C, ~"a", {~"GET", ~"a"}, ~"acme") end,
                ~"check_url: the request must be a map"
            },
            {
                fun(C) -> permitio:check_url(C, ~"a", Url, undefined) end,
                <<"check_url: tenant ", ?NOT_A_TEXT>>
            },
            {fun(C) -> permitio:check_url(C, ~"a", Url, ~"") end, ~"check_url: tenant is blank"},
            {
                fun(C) -> permitio:check_url(C, ~"a", Url, ~"acme", #{contxt => #{}}) end,
                ~"check_url: the map of options has no field contxt"
            },
            {
                fun(C) -> permitio:get_user_tenants(C, #{~"key" => ~"a"}) end,
                ~"get_user_tenants: user needs the atom key as a key, not a text"
            },
            {
                fun(C) -> permitio:get_user_tenants(C, ~"a", #{tenants => []}) end,
                ~"get_user_tenants: the map of options has no field tenants"
            },
            {
                fun(C) -> permitio:get_user_permissions(C, ~" ") end,
                ~"get_user_permissions: user is blank"
            },
            {fun(C) -> permitio:get_user_permissions(C, ~"a", #{tenants => []}) end, <<
                "get_user_permissions: tenants must be a list with at least one text. ",
                "Leave it out to ask for all"
            >>},
            {
                fun(C) -> permitio:get_user_permissions(C, ~"a", #{tenant => ~"acme"}) end,
                ~"get_user_permissions: the map of options has no field tenant"
            },
            {
                fun(C) -> permitio:get_user_permissions(C, ~"a", null) end,
                ~"get_user_permissions: the options must be a map"
            },
            {
                fun(C) -> permitio:get_authorized_users(C, ~"", ~"document") end,
                ~"get_authorized_users: action is blank"
            },
            {
                fun(C) -> permitio:get_authorized_users(C, ~"read", #{key => ~"a"}) end,
                ~"get_authorized_users: resource needs the field type"
            },
            {
                fun(C) -> permitio:get_authorized_users(C, ~"read", ~"document", []) end,
                ~"get_authorized_users: the options must be a map"
            },
            {
                fun(C) -> permitio:get_local_role_assignments(C, #{tenants => ~"a"}) end,
                ~"get_local_role_assignments: the options have no tenants"
            },
            {
                fun(C) -> permitio:get_local_role_assignments(C, #{user => ~""}) end,
                ~"get_local_role_assignments: user is blank. Give a value, or leave it out"
            },
            {
                fun(C) ->
                    All = permitio:get_all_local_role_assignments(C, #{per_page => 0}),
                    permitio_pages:next(All)
                end,
                ~"get_local_role_assignments: per_page must be an integer from 1"
            }
        ]
    ].

without_a_default_tenant_a_resource_needs_one_test_() ->
    Problem = ~"has no tenant, and the client has no default tenant",
    Named = #{type => ~"document", tenant => ~"acme"},
    [
        {Title,
            ?_assertEqual(
                <<Start/binary, " ", Problem/binary>>, refused(#{default_tenant => none}, Ask)
            )}
     || {Title, Start, Ask} <- [
            {"check", ~"check: resource", fun(Client) ->
                permitio:check(Client, ~"a", ~"read", ~"document")
            end},
            {"bulk_check", ~"bulk_check: checks[1].resource", fun(Client) ->
                permitio:bulk_check(Client, [question(#{resource => Named}), question(#{})])
            end},
            {"filter_objects", ~"bulk_check: objects[1]", fun(Client) ->
                permitio:filter_objects(Client, ~"a", ~"read", [Named, ~"document"])
            end},
            {"get_authorized_users", ~"get_authorized_users: resource", fun(Client) ->
                permitio:get_authorized_users(Client, ~"read", ~"document")
            end}
        ]
    ].

%% Replies that are no answer

never_takes_a_failure_for_a_decision_test_() ->
    Check = fun(Client) -> permitio:check(Client, ~"a", ~"read", ~"document") end,
    Again = #{max_retries => 1, max_backoff => 0},
    [
        {
            integer_to_list(Status),
            ?_test(begin
                Replies = lists:duplicate(Sent, {reply, Status, [], ~"{\"allow\":true}"}),
                {{error, Error}, Requests} = ask(Again, Replies, Check),
                ?assertMatch(#{kind := Kind, operation := ~"check"}, Error),
                ?assertEqual(Sent, length(Requests))
            end)
        }
     || {Status, Kind, Sent} <- [
            {301, unexpected_response, 1},
            {302, unexpected_response, 1},
            {304, unexpected_response, 1},
            {307, unexpected_response, 1},
            {400, api, 1},
            {401, unauthorized, 1},
            {403, forbidden, 1},
            {404, not_found, 1},
            {405, api, 1},
            {409, conflict, 1},
            {422, validation, 1},
            {429, rate_limited, 2},
            {500, server, 2},
            {501, server, 1},
            {502, server, 2},
            {503, server, 2},
            {504, server, 2}
        ]
    ].

a_call_without_a_whole_reply_has_no_decision_test_() ->
    Check = fun(Client) -> permitio:check(Client, ~"a", ~"read", ~"document") end,
    [
        {Title,
            ?_test(begin
                {{error, Error}, Requests} = ask(Options#{max_backoff => 0}, Plan, Check),
                ?assertMatch(#{kind := Kind}, Error),
                ?assertEqual(length(Plan), length(Requests))
            end)}
     || {Title, Options, Plan, Kind} <- [
            {"no reply", #{max_retries => 1}, [drop, drop], connection},
            {"a cut reply", #{max_retries => 1}, [cut, cut], connection},
            {"too late", #{pdp_timeout => 100}, [{stall, 2000}], timeout}
        ]
    ].

a_later_attempt_can_give_the_decision_test() ->
    Plan = [{reply, 503, [], ~""}, drop, {reply, 200, #{allow => true}}],
    {Result, Sent} = ask(#{max_retries => 2, max_backoff => 0}, Plan, fun(Client) ->
        permitio:check(Client, ~"a", ~"read", ~"document")
    end),
    ?assertEqual({ok, true}, Result),
    ?assertMatch([Same, Same, Same], Sent).

refuses_a_body_that_no_call_can_read_test_() ->
    [
        {
            <<Name/binary, " ", Body/binary>>,
            ?_assertMatch(
                {{error, #{kind := unexpected_response, status := 200, operation := Name}}, [_]},
                ask([{reply, 200, [], Body}], Ask)
            )
        }
     || {Name, Ask} <- calls(),
        Body <- [
            ~"",
            ~" ",
            ~"<html></html>",
            ~"null",
            ~"true",
            ~"\"true\"",
            ~"{\"allow\":true",
            ~"{\"allow\":t",
            ~"{\"allow\":true}{\"allow\":true}",
            ~"{\"allow\":true} x",
            ~"{\"allow\":true,\"allow\":true}",
            ~"{\"allow\":false,\"allow\":true}"
        ]
    ].

%% Each call has its own reader, so each needs a reply that only this reader refuses.
refuses_the_whole_reply_for_one_wrong_entry_test_() ->
    Tenant = #{key => ~"a", attributes => #{}},
    Entry = #{allow => true, tenant => Tenant},
    Bodies = #{
        ~"check" => #{allow => ~"true"},
        ~"bulk_check" => #{allow => [#{allow => 1}]},
        ~"check_in_all_tenants" => #{allowed_tenants => [Entry, #{allow => true}]},
        ~"check_url" => #{result => true},
        ~"get_user_tenants" => [Tenant, #{attributes => #{}}],
        ~"get_user_permissions" => #{a => #{permissions => []}, b => #{}},
        ~"get_authorized_users" => #{resource => ~"a", tenant => ~"b", users => #{a => [#{}]}},
        ~"get_local_role_assignments" => [#{user => ~"a", role => ~"b"}]
    },
    [
        {Name,
            ?_assertMatch(
                {{error, #{kind := unexpected_response, operation := Name}}, [_]},
                ask([{reply, 200, map_get(Name, Bodies)}], Ask)
            )}
     || {Name, Ask} <- calls()
    ].

says_that_only_the_container_serves_a_call_test_() ->
    [
        {
            <<Name/binary, " ", (integer_to_binary(Status))/binary>>,
            ?_test(begin
                {{error, #{message := Message}}, [_]} = ask([{reply, Status, [], ~""}], Ask),
                Says = string:find(Message, ?CONTAINER),
                IsContainerOnly = lists:member(Name, [
                    ~"check_in_all_tenants", ~"check_url", ~"get_local_role_assignments"
                ]),
                ?assertEqual(IsContainerOnly, Says =/= nomatch),
                ?assertEqual(
                    Name =:= ~"check_in_all_tenants",
                    string:find(Message, "permitio:get_user_permissions/2") =/= nomatch
                )
            end)
        }
     || {Name, Ask} <- calls(), Status <- [404, 405, 501]
    ].

calls() ->
    Url = #{method => ~"GET", url => ~"https://a.b"},
    [
        {~"check", fun(Client) -> permitio:check(Client, ~"a", ~"read", ~"document") end},
        {~"bulk_check", fun(Client) -> permitio:bulk_check(Client, [question(#{})]) end},
        {~"bulk_check", fun(Client) ->
            permitio:filter_objects(Client, ~"a", ~"read", [~"document"])
        end},
        {~"check_in_all_tenants", fun(Client) ->
            permitio:check_in_all_tenants(Client, ~"a", ~"read", ~"document")
        end},
        {~"check_url", fun(Client) -> permitio:check_url(Client, ~"a", Url, ~"acme") end},
        {~"get_user_tenants", fun(Client) -> permitio:get_user_tenants(Client, ~"a") end},
        {~"get_user_permissions", fun(Client) ->
            permitio:get_user_permissions(Client, ~"a")
        end},
        {~"get_authorized_users", fun(Client) ->
            permitio:get_authorized_users(Client, ~"read", ~"document")
        end},
        {~"get_local_role_assignments", fun permitio:get_local_role_assignments/1}
    ].

%% Helpers

question(Changes) ->
    maps:merge(
        #{user => ~"alice", action => ~"read", resource => ~"document:report"}, Changes
    ).

body(User, Resource, Tenant) ->
    #{
        ~"user" => #{~"key" => User},
        ~"action" => ~"read",
        ~"resource" => Resource#{
            ~"tenant" => Tenant, ~"context" => #{~"tenant" => Tenant}
        }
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
    refused(#{}, Fun).

refused(Options, Fun) ->
    {{error, #{kind := invalid_argument, message := Message}}, []} = ask(Options, [], Fun),
    Message.
