-module(permitio_elements_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

-define(CONFIG, ~"config|1").
-define(TOKEN, ~"elements-token-0123456789").

%% The login

login_as_hides_the_url_and_the_tokens_test() ->
    Reply = #{
        redirect_url => ~"https://example.com/login?token=canary-in-the-url",
        token => ~"canary-of-the-session",
        element_bearer_token => ~"canary-of-the-user"
    },
    permitio_fixture:run([{reply, 200, Reply}], fun(Client, Stub) ->
        {ok, Login} = permitio_elements:login_as(Client, ~"ann|1", ~"acme"),
        ?assertMatch(#{error := null, error_code := null}, Login),
        ?assertEqual(nomatch, re:run(io_lib:format("~tp", [Login]), "canary")),
        ?assertMatch(
            #{
                redirect_url := ~"https://example.com/login?token=canary-in-the-url",
                token := ~"canary-of-the-session",
                elements_token := ~"canary-of-the-user"
            },
            permitio:reveal(Login)
        ),
        ?assertEqual(
            [
                {~"POST", ~"/v2/auth/elements_login_as", #{
                    ~"user_id" => ~"ann|1", ~"tenant_id" => ~"acme"
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% The key of a user can be their email, and a reply has it as a hidden value.
login_as_takes_a_hidden_value_as_the_user_test() ->
    Reply = {reply, 200, #{redirect_url => ~"https://example.com"}},
    permitio_fixture:run([Reply], fun(Client, Stub) ->
        Email = permitio_hidden:wrap(~"ann@example.com"),
        ?assertMatch({ok, _}, permitio_elements:login_as(Client, Email, ~"acme")),
        ?assertMatch(
            [{_, _, #{~"user_id" := ~"ann@example.com", ~"tenant_id" := ~"acme"}}],
            permitio_fixture:sent(Stub)
        )
    end).

a_refused_login_is_a_reply_without_tokens_test() ->
    Reply = #{
        redirect_url => ~"https://example.com/denied",
        error => ~"The user is not in the tenant",
        error_code => 4010
    },
    permitio_fixture:run([{reply, 200, Reply}], fun(Client, _) ->
        ?assertMatch(
            {ok, #{
                error := ~"The user is not in the tenant",
                error_code := 4010,
                token := null,
                elements_token := null
            }},
            permitio_elements:login_as(Client, ~"ann", ~"acme")
        )
    end).

%% The token

takes_the_hidden_token_of_a_login_in_place_of_the_api_key_test() ->
    Login = #{redirect_url => ~"https://example.com", element_bearer_token => ?TOKEN},
    Plan = [{reply, 200, Login}, {reply, 200, request(~"pending")}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, #{elements_token := Token}} = permitio_elements:login_as(Client, ~"ann", ~"acme"),
        ?assert(is_function(Token, 0)),
        {ok, _} = permitio_elements:get_access_request(Client, ?CONFIG, Token, ~"request|1"),
        ?assertEqual(
            [~"Bearer permit_key_FAKEFAKEFAKE", <<"Bearer ", ?TOKEN/binary>>],
            permitio_fixture:header(Stub, ~"authorization")
        )
    end).

each_function_sends_the_token_and_no_error_shows_it_test_() ->
    Reply = {reply, 403, #{message => <<"refused for ", ?TOKEN/binary>>}},
    Ask = #{details => #{role => ~"editor", tenant => ~"acme"}},
    Approve = #{details => #{resource => ~"document", tenant => ~"acme"}},
    [
        {atom_to_list(Name), fun() ->
            permitio_fixture:run([Reply], fun(Client, Stub) ->
                Arguments = [Client, ?CONFIG, ?TOKEN | More],
                {error, Error} = apply(permitio_elements, Name, Arguments),
                ?assertMatch(#{kind := forbidden}, Error),
                Printed = io_lib:format("~tp", [Error]),
                ?assertMatch({match, _}, re:run(Printed, "refused for")),
                ?assertEqual(nomatch, re:run(Printed, ?TOKEN)),
                ?assertEqual(
                    [<<"Bearer ", ?TOKEN/binary>>],
                    permitio_fixture:header(Stub, ~"authorization")
                )
            end)
        end}
     || {Name, More} <- [
            {list_access_requests, []},
            {get_access_request, [~"1"]},
            {create_access_request, [Ask]},
            {update_access_request_reviewer, [~"1", #{}]},
            {approve_access_request, [~"1", #{}]},
            {deny_access_request, [~"1", #{}]},
            {cancel_access_request, [~"1"]},
            {list_operation_approvals, []},
            {get_operation_approval, [~"1"]},
            {create_operation_approval, [Approve]},
            {update_operation_approval_reviewer, [~"1", #{}]},
            {approve_operation_approval, [~"1", #{}]},
            {deny_operation_approval, [~"1", #{}]},
            {cancel_operation_approval, [~"1"]}
        ]
    ].

%% Access requests

list_access_requests_sends_the_filters_and_the_page_test() ->
    Plan = [{reply, 200, #{data => [request(~"pending")], total_count => 7}}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, Page} = permitio_elements:list_access_requests(Client, ?CONFIG, ?TOKEN, #{
            resource => ~"document",
            resource_instance_id => ~"doc 1",
            role => ~"editor",
            status => ~"pending",
            tenant => ~"acme",
            page => 2,
            per_page => 5
        }),
        ?assertMatch(
            #{
                items := [#{status := ~"pending", details := #{role := ~"editor"}}],
                total_count := 7
            },
            Page
        ),
        ?assertEqual(
            [
                {
                    ~"GET",
                    <<"/v2/elements/p/e/config/config%7C1/access_requests?resource=document",
                        "&resource_instance_id=doc%201&role=editor&status=pending&tenant=acme",
                        "&page=2&per_page=5">>,
                    none
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    Empty = {reply, 200, #{data => []}},
    permitio_fixture:run([Empty, Empty, Empty], fun(Client, Stub) ->
        ?assertMatch(
            {ok, #{items := []}}, permitio_elements:list_access_requests(Client, ?CONFIG, ?TOKEN)
        ),
        All = permitio_elements:all_access_requests(Client, ?CONFIG, ?TOKEN),
        ?assertEqual({ok, []}, permitio_pages:to_list(All)),
        ?assertMatch(
            {ok, #{items := []}},
            permitio_elements:list_operation_approvals(Client, ?CONFIG, ?TOKEN)
        ),
        Path = ~"/v2/elements/p/e/config/config%7C1",
        ?assertEqual(
            [
                {~"GET", <<Path/binary, "/access_requests?page=1">>, none},
                {~"GET", <<Path/binary, "/access_requests?page=1&per_page=100">>, none},
                {~"GET", <<Path/binary, "/operation_approval?page=1">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_access_requests_reads_page_after_page_as_the_user_test() ->
    Plan = [
        {reply, 200, #{data => [request(~"pending")]}},
        {reply, 200, #{data => [request(~"denied")]}},
        {reply, 200, #{data => []}}
    ],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_elements:all_access_requests(Client, ?CONFIG, ?TOKEN, #{
            role => ~"editor"
        }),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Requests} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{status := ~"pending"}, #{status := ~"denied"}], Requests),
        Path = ~"/v2/elements/p/e/config/config%7C1/access_requests?role=editor",
        ?assertEqual(
            [
                {~"GET", <<Path/binary, "&page=1&per_page=100">>, none},
                {~"GET", <<Path/binary, "&page=2&per_page=100">>, none},
                {~"GET", <<Path/binary, "&page=3&per_page=100">>, none}
            ],
            permitio_fixture:sent(Stub)
        ),
        ?assertEqual(
            lists:duplicate(3, <<"Bearer ", ?TOKEN/binary>>),
            permitio_fixture:header(Stub, ~"authorization")
        )
    end).

create_and_get_an_access_request_test() ->
    Reply = {reply, 200, request(~"pending")},
    permitio_fixture:run([Reply, Reply], fun(Client, Stub) ->
        {ok, Created} = permitio_elements:create_access_request(Client, ?CONFIG, ?TOKEN, #{
            details => #{role => ~"editor", tenant => ~"acme"}, reason => ~"I write the minutes"
        }),
        ?assertMatch(#{id := ~"1", details := #{role := ~"editor"}}, Created),
        ?assertEqual(
            {ok, Created},
            permitio_elements:get_access_request(Client, ?CONFIG, ?TOKEN, ~"request|1")
        ),
        ?assertEqual(
            [
                {~"POST", ~"/v2/elements/p/e/config/config%7C1/access_requests", #{
                    ~"access_request_details" => #{~"role" => ~"editor", ~"tenant" => ~"acme"},
                    ~"reason" => ~"I write the minutes"
                }},
                {~"GET", ~"/v2/elements/p/e/config/config%7C1/access_requests/request%7C1", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

approve_deny_and_cancel_an_access_request_test() ->
    Plan = [{reply, 200, request(Status)} || Status <- [~"approved", ~"denied", ~"canceled"]],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Review = #{reviewer_comment => ~"For one month"},
        ?assertMatch(
            {ok, #{status := ~"approved"}},
            permitio_elements:approve_access_request(
                Client, ?CONFIG, ?TOKEN, ~"request|1", Review
            )
        ),
        ?assertMatch(
            {ok, #{status := ~"denied"}},
            permitio_elements:deny_access_request(Client, ?CONFIG, ?TOKEN, ~"request|1", Review)
        ),
        ?assertMatch(
            {ok, #{status := ~"canceled"}},
            permitio_elements:cancel_access_request(Client, ?CONFIG, ?TOKEN, ~"request|1")
        ),
        Path = ~"/v2/elements/p/e/config/config%7C1/access_requests/request%7C1",
        Sent = #{~"reviewer_comment" => ~"For one month"},
        ?assertEqual(
            [
                {~"PUT", <<Path/binary, "/approve">>, Sent},
                {~"PUT", <<Path/binary, "/deny">>, Sent},
                {~"PUT", <<Path/binary, "/cancel">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

update_access_request_reviewer_can_change_the_role_test() ->
    permitio_fixture:run([{reply, 200, request(~"pending")}], fun(Client, Stub) ->
        {ok, _} = permitio_elements:update_access_request_reviewer(
            Client, ?CONFIG, ?TOKEN, ~"request|1", #{role => ~"viewer"}
        ),
        ?assertEqual(
            [
                {
                    ~"PATCH",
                    ~"/v2/elements/p/e/config/config%7C1/access_requests/request%7C1/reviewer",
                    #{~"role" => ~"viewer"}
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% Operation approvals

list_operation_approvals_sends_the_filters_and_the_page_test() ->
    Plan = [{reply, 200, #{data => [approval(~"pending")], total_count => 7}}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, Page} = permitio_elements:list_operation_approvals(Client, ?CONFIG, ?TOKEN, #{
            resource => ~"document",
            resource_instance => ~"doc 1",
            status => ~"pending",
            page => 2,
            per_page => 5
        }),
        ?assertMatch(
            #{
                items := [#{status := ~"pending", details := #{resource_instance := ~"doc-1"}}],
                total_count := 7
            },
            Page
        ),
        ?assertEqual(
            [
                {
                    ~"GET",
                    <<"/v2/elements/p/e/config/config%7C1/operation_approval?resource=document",
                        "&resource_instance=doc%201&status=pending&page=2&per_page=5">>,
                    none
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

create_and_get_an_operation_approval_test() ->
    Reply = {reply, 200, approval(~"pending")},
    permitio_fixture:run([Reply, Reply], fun(Client, Stub) ->
        {ok, Created} = permitio_elements:create_operation_approval(Client, ?CONFIG, ?TOKEN, #{
            details => #{resource => ~"document", resource_instance => ~"doc-1", tenant => ~"acme"}
        }),
        ?assertMatch(#{id := ~"1", details := #{resource_instance := ~"doc-1"}}, Created),
        ?assertEqual(
            {ok, Created},
            permitio_elements:get_operation_approval(Client, ?CONFIG, ?TOKEN, ~"approval|1")
        ),
        Path = ~"/v2/elements/p/e/config/config%7C1/operation_approval",
        ?assertEqual(
            [
                {~"POST", Path, #{
                    ~"access_request_details" => #{
                        ~"resource" => ~"document",
                        ~"resource_instance" => ~"doc-1",
                        ~"tenant" => ~"acme"
                    }
                }},
                {~"GET", <<Path/binary, "/approval%7C1">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

approve_deny_and_cancel_an_operation_approval_test() ->
    Plan = [{reply, 200, approval(Status)} || Status <- [~"approved", ~"denied", ~"canceled"]],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Review = #{reviewer_comment => ~"Only today"},
        ?assertMatch(
            {ok, #{status := ~"approved"}},
            permitio_elements:approve_operation_approval(
                Client, ?CONFIG, ?TOKEN, ~"approval|1", Review
            )
        ),
        ?assertMatch(
            {ok, #{status := ~"denied"}},
            permitio_elements:deny_operation_approval(
                Client, ?CONFIG, ?TOKEN, ~"approval|1", Review
            )
        ),
        ?assertMatch(
            {ok, #{status := ~"canceled"}},
            permitio_elements:cancel_operation_approval(Client, ?CONFIG, ?TOKEN, ~"approval|1")
        ),
        Path = ~"/v2/elements/p/e/config/config%7C1/operation_approval/approval%7C1",
        Sent = #{~"reviewer_comment" => ~"Only today"},
        ?assertEqual(
            [
                {~"PUT", <<Path/binary, "/approve">>, Sent},
                {~"PUT", <<Path/binary, "/deny">>, Sent},
                {~"PUT", <<Path/binary, "/cancel">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

update_operation_approval_reviewer_test() ->
    permitio_fixture:run([{reply, 200, approval(~"pending")}], fun(Client, Stub) ->
        {ok, _} = permitio_elements:update_operation_approval_reviewer(
            Client, ?CONFIG, ?TOKEN, ~"approval|1", #{reviewer_comment => ~"I look at it today"}
        ),
        ?assertEqual(
            [
                {
                    ~"PATCH",
                    <<"/v2/elements/p/e/config/config%7C1/operation_approval/approval%7C1",
                        "/reviewer">>,
                    #{~"reviewer_comment" => ~"I look at it today"}
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% What is sent again

%% After a server error the first request may have decided, and the API refuses the second one.
decides_only_once_test_() ->
    Options = #{max_retries => 1, max_backoff => 0},
    [
        {Title, fun() ->
            permitio_fixture:run(Options, [{reply, 503, #{}}], fun(Client, _) ->
                ?assertMatch({error, #{status := 503}}, Call(Client))
            end),
            Plan = [{reply, 429, #{}}, {reply, 200, Reply}],
            permitio_fixture:run(Options, Plan, fun(Client, _) ->
                ?assertMatch({ok, _}, Call(Client))
            end)
        end}
     || {Title, Call, Reply} <- [
            {"approve an access request",
                fun(Client) ->
                    permitio_elements:approve_access_request(Client, ?CONFIG, ?TOKEN, ~"1", #{})
                end,
                request(~"approved")},
            {"deny an access request",
                fun(Client) ->
                    permitio_elements:deny_access_request(Client, ?CONFIG, ?TOKEN, ~"1", #{})
                end,
                request(~"denied")},
            {"cancel an access request",
                fun(Client) ->
                    permitio_elements:cancel_access_request(Client, ?CONFIG, ?TOKEN, ~"1")
                end,
                request(~"canceled")},
            {"approve an operation approval",
                fun(Client) ->
                    permitio_elements:approve_operation_approval(
                        Client, ?CONFIG, ?TOKEN, ~"1", #{}
                    )
                end,
                approval(~"approved")},
            {"deny an operation approval",
                fun(Client) ->
                    permitio_elements:deny_operation_approval(Client, ?CONFIG, ?TOKEN, ~"1", #{})
                end,
                approval(~"denied")},
            {"cancel an operation approval",
                fun(Client) ->
                    permitio_elements:cancel_operation_approval(Client, ?CONFIG, ?TOKEN, ~"1")
                end,
                approval(~"canceled")}
        ]
    ].

%% What is refused, before a request is sent

refuses_test_() ->
    Text = "must be text as a binary, such as ~\"alice\"",
    [
        {Message, fun() ->
            permitio_fixture:run([], fun(Client, Stub) ->
                {error, Error} = Call(Client),
                ?assertMatch(#{kind := invalid_argument}, Error),
                ?assertEqual(list_to_binary(Message), map_get(message, Error)),
                ?assertEqual([], permitio_fixture:sent(Stub))
            end)
        end}
     || {Call, Message} <- [
            {
                fun(Client) -> permitio_elements:login_as(Client, "ann", ~"acme") end,
                "elements_login_as: user " ++ Text
            },
            {
                fun(Client) -> permitio_elements:login_as(Client, ~"ann", undefined) end,
                "elements_login_as: tenant " ++ Text
            },
            %% The reply of a refused login has `null` as the token.
            {get_request(?CONFIG, null), "get_elements_access_request: elements_token " ++ Text},
            {get_request(?CONFIG, ~" "), "get_elements_access_request: elements_token is blank"},
            {
                get_request(?CONFIG, ~"two parts"),
                "get_elements_access_request: elements_token has a space, a line break or another "
                "character that no token has"
            },
            {
                get_request(~"", ?TOKEN),
                "get_elements_access_request: elements_config_id is blank"
            },
            {
                list_requests(#{rol => ~"editor"}),
                "list_elements_access_requests: the options have no rol"
            },
            {
                list_requests(#{tenant => ~""}),
                "list_elements_access_requests: tenant is blank. Give a value, or leave it out"
            },
            {
                fun(Client) ->
                    permitio_elements:list_operation_approvals(Client, ?CONFIG, ?TOKEN, #{
                        resource_instance => ~""
                    })
                end,
                "list_operation_approvals: resource_instance is blank. "
                "Give a value, or leave it out"
            },
            {
                fun(Client) ->
                    permitio_elements:create_access_request(Client, ?CONFIG, ?TOKEN, #{
                        details => #{tenant => ~"acme"}
                    })
                end,
                "create_elements_access_request: request.details needs the field role"
            },
            {
                fun(Client) ->
                    permitio_elements:create_operation_approval(Client, ?CONFIG, ?TOKEN, #{
                        details => #{tenant => ~"acme"}
                    })
                end,
                "create_operation_approval: approval.details needs the field resource"
            },
            {
                fun(Client) ->
                    permitio_elements:approve_access_request(Client, ?CONFIG, ?TOKEN, ~"1", #{
                        role => ~"viewer"
                    })
                end,
                "approve_elements_access_request: review.role is ignored by the API here. Set it "
                "with permitio_elements:update_access_request_reviewer/5 first"
            },
            {
                fun(Client) ->
                    permitio_elements:deny_access_request(Client, ?CONFIG, ?TOKEN, ~"1", #{
                        role => ~"viewer"
                    })
                end,
                "deny_elements_access_request: review has no field role"
            }
        ]
    ].

get_request(Config, Token) ->
    fun(Client) -> permitio_elements:get_access_request(Client, Config, Token, ~"1") end.

list_requests(Options) ->
    fun(Client) ->
        permitio_elements:list_access_requests(Client, ?CONFIG, ?TOKEN, Options)
    end.

%% Replies

request(Status) ->
    (common(Status))#{
        access_request_details => #{resource => ~"document", role => ~"editor", tenant => ~"acme"}
    }.

approval(Status) ->
    (common(Status))#{
        access_request_details => #{
            resource => ~"document", resource_instance => ~"doc-1", tenant => ~"acme"
        }
    }.

common(Status) ->
    #{
        id => ~"1",
        organization_id => ~"o",
        project_id => ~"p",
        environment_id => ~"e",
        requesting_user_id => ~"2",
        status => Status,
        created_at => ~"2026-01-02T03:04:05",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.
