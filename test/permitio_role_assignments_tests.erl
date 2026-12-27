-module(permitio_role_assignments_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

-define(PATH, "/v2/facts/p/e/role_assignments").
-define(IN_TENANT, #{user => ~"ann", role => ~"admin", tenant => ~"acme"}).
-define(ON_INSTANCE, #{
    user => ~"bob", role => ~"editor", tenant => ~"acme", resource_instance => ~"document:doc-1"
}).

%% Lists

list_sends_the_filters_and_the_page_test() ->
    Plan = [{reply, 200, #{data => [assignment(~"editor")], total_count => 7}}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, Page} = permitio_role_assignments:list(Client, #{
            user => [~"ann", ~"c&d"],
            role => ~"editor",
            tenant => [~"acme"],
            resource => ~"document",
            resource_instance => ~"document:doc-1",
            include_total_count => true,
            page => 2,
            per_page => 5
        }),
        ?assertMatch(
            #{items := [#{role := ~"editor"}], total_count := 7, page_count := null}, Page
        ),
        ?assertEqual(
            [
                {
                    ~"GET",
                    <<?PATH, "?user=ann&user=c%26d&role=editor&tenant=acme&resource=document",
                        "&resource_instance=document%3Adoc-1&include_total_count=true",
                        "&page=2&per_page=5">>,
                    none
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    Empty = {reply, 200, #{data => []}},
    permitio_fixture:run([Empty, Empty, Empty, Empty], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_role_assignments:list(Client)),
        ?assertEqual({ok, []}, permitio_pages:to_list(permitio_role_assignments:all(Client))),
        ?assertMatch({ok, #{items := []}}, permitio_role_assignments:list_detailed(Client)),
        ?assertEqual(
            {ok, []}, permitio_pages:to_list(permitio_role_assignments:all_detailed(Client))
        ),
        ?assertEqual(
            [
                {~"GET", <<?PATH, "?page=1">>, none},
                {~"GET", <<?PATH, "?page=1&per_page=1000">>, none},
                {~"GET", <<?PATH, "/detailed?page=1">>, none},
                {~"GET", <<?PATH, "/detailed?page=1&per_page=1000">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Plan = [
        {reply, 200, [assignment(~"admin")]},
        {reply, 200, [assignment(~"editor")]},
        {reply, 200, []}
    ],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_role_assignments:all(Client, #{tenant => ~"acme"}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Assignments} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{role := ~"admin"}, #{role := ~"editor"}], Assignments),
        ?assertEqual(
            [
                {~"GET", <<?PATH, "?tenant=acme&page=1&per_page=1000">>, none},
                {~"GET", <<?PATH, "?tenant=acme&page=2&per_page=1000">>, none},
                {~"GET", <<?PATH, "?tenant=acme&page=3&per_page=1000">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

list_detailed_hides_the_personal_data_test() ->
    Plan = [{reply, 200, #{data => [detailed(~"admin")], total_count => 1}}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, #{items := [Assignment], total_count := 1} = Page} =
            permitio_role_assignments:list_detailed(Client, #{user => ~"ann"}),
        ?assertMatch(
            #{
                role := #{key := ~"admin", name := ~"Admin"},
                tenant := #{key := ~"acme"},
                resource_instance := null
            },
            Assignment
        ),
        #{user := #{key := ~"ann", email := Email, attributes := Attributes}} = Assignment,
        ?assertEqual(~"ann@example.com", Email()),
        ?assertEqual(#{~"city" => ~"Oslo"}, Attributes()),
        ?assertEqual(nomatch, re:run(io_lib:format("~tp", [Page]), "ann@example|Oslo")),
        ?assertEqual(
            [{~"GET", <<?PATH, "/detailed?user=ann&page=1">>, none}], permitio_fixture:sent(Stub)
        )
    end).

all_detailed_reads_page_after_page_test() ->
    Plan = [
        {reply, 200, #{data => [detailed(~"admin")]}},
        {reply, 200, #{data => [detailed(~"editor")]}},
        {reply, 200, #{data => []}}
    ],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_role_assignments:all_detailed(Client, #{resource => ~"document"}),
        {ok, Assignments} = permitio_pages:to_list(Iterator),
        ?assertMatch(
            [#{role := #{key := ~"admin"}}, #{role := #{key := ~"editor"}}], Assignments
        ),
        Path = ~"/v2/facts/p/e/role_assignments/detailed?resource=document",
        ?assertEqual(
            [
                {~"GET", <<Path/binary, "&page=1&per_page=1000">>, none},
                {~"GET", <<Path/binary, "&page=2&per_page=1000">>, none},
                {~"GET", <<Path/binary, "&page=3&per_page=1000">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% One assignment

assign_test() ->
    permitio_fixture:run([{reply, 201, assignment(~"editor")}], fun(Client, Stub) ->
        {ok, Assignment} = permitio_role_assignments:assign(Client, ?ON_INSTANCE),
        ?assertMatch(#{role := ~"editor", resource_instance := ~"document:doc-1"}, Assignment),
        ?assertEqual([{~"POST", <<?PATH>>, on_instance()}], permitio_fixture:sent(Stub))
    end).

unassign_test() ->
    permitio_fixture:run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_role_assignments:unassign(Client, ?IN_TENANT)),
        ?assertEqual([{~"DELETE", <<?PATH>>, in_tenant()}], permitio_fixture:sent(Stub))
    end).

%% Several assignments

bulk_assign_names_the_policy_for_missing_users_test() ->
    Plan = [{reply, 200, #{assignments_created => Count}} || Count <- [2, 1]],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Assignments = [?IN_TENANT, ?ON_INSTANCE],
        ?assertEqual(
            {ok, #{assignments_created => 2}},
            permitio_role_assignments:bulk_assign(Client, Assignments)
        ),
        ?assertEqual(
            {ok, #{assignments_created => 1}},
            permitio_role_assignments:bulk_assign(Client, Assignments, #{
                missing_users => ~"ignore"
            })
        ),
        Sent = [in_tenant(), on_instance()],
        ?assertEqual(
            [
                {~"POST", <<?PATH, "/bulk?missing_user_policy=fail">>, Sent},
                {~"POST", <<?PATH, "/bulk?missing_user_policy=ignore">>, Sent}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

bulk_unassign_test() ->
    permitio_fixture:run([{reply, 200, #{assignments_removed => 1}}], fun(Client, Stub) ->
        ?assertEqual(
            {ok, #{assignments_removed => 1}},
            permitio_role_assignments:bulk_unassign(Client, [?IN_TENANT, ?ON_INSTANCE])
        ),
        ?assertEqual(
            [{~"DELETE", <<?PATH, "/bulk">>, [in_tenant(), on_instance()]}],
            permitio_fixture:sent(Stub)
        )
    end).

%% What is sent again, and what waits

sends_again_only_what_is_safe_test_() ->
    Options = #{max_retries => 1, max_backoff => 0},
    Assign = fun(Role) ->
        fun(Client) ->
            permitio_role_assignments:assign(Client, #{
                user => ~"ann", role => Role, tenant => ~"acme"
            })
        end
    end,
    [
        {Title, fun() ->
            Plan = [{reply, 503, #{}} | [{reply, 200, Second} || Second =/= none]],
            permitio_fixture:run(Options, Plan, fun(Client, _) ->
                case {Second, Call(Client)} of
                    {none, Result} -> ?assertMatch({error, #{status := 503}}, Result);
                    {_, Result} -> ?assertMatch({ok, _}, Result)
                end
            end)
        end}
     || {Title, Call, Second} <- [
            {"the API returns an assignment that is there", Assign(~"admin"), assignment(~"admin")},
            %% The API answers 409 the second time, which would look like a conflict.
            {"the API refuses the same membership of a tenant twice",
                Assign(~"__role_tenant_association"), none},
            {"the API skips the assignments that are there",
                fun(Client) -> permitio_role_assignments:bulk_assign(Client, [?IN_TENANT]) end, #{
                    assignments_created => 0
                }}
        ]
    ].

only_changes_of_one_assignment_can_wait_for_the_pdp_test() ->
    Plan = [{reply, 200, assignment(~"admin")}, {reply, 204, [], ~""}],
    Options = #{facts_via_pdp => true, scope => unset},
    permitio_fixture:run(Options, Plan, fun(Client, Stub) ->
        View = permitio:wait_for_sync(Client, {1500, fail}),
        {ok, _} = permitio_role_assignments:assign(View, ?IN_TENANT),
        ok = permitio_role_assignments:unassign(View, ?IN_TENANT),
        [
            ?assertMatch({error, #{kind := invalid_argument}}, Result)
         || Result <- [
                permitio_role_assignments:list(View),
                permitio_role_assignments:list_detailed(View),
                permitio_role_assignments:bulk_assign(View, [?IN_TENANT]),
                permitio_role_assignments:bulk_unassign(View, [?IN_TENANT])
            ]
        ],
        ?assertEqual(
            [
                {~"POST", ~"/facts/role_assignments", in_tenant()},
                {~"DELETE", ~"/facts/role_assignments", in_tenant()}
            ],
            permitio_fixture:sent(Stub)
        ),
        ?assertEqual([~"1.5", ~"1.5"], permitio_fixture:header(Stub, ~"x-wait-timeout")),
        ?assertEqual([~"fail", ~"fail"], permitio_fixture:header(Stub, ~"x-timeout-policy"))
    end).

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
            {list(#{users => ~"ann"}), "list_role_assignments: the options have no users"},
            {
                list(#{user => []}),
                "list_role_assignments: user is empty. Leave it out, or name at least one"
            },
            {
                list(#{tenant => null}),
                "list_role_assignments: tenant is not set. Leave it out"
            },
            {
                list(#{role => [~"admin", ~" "]}),
                "list_role_assignments: role is blank. Give a value, or leave it out"
            },
            {list(#{user => "ann"}), "list_role_assignments: user " ++ Text},
            {
                list(#{include_total_count => 1}),
                "list_role_assignments: include_total_count must be true or false"
            },
            {
                first(fun permitio_role_assignments:all/2, #{include_total_count => true}),
                "list_role_assignments: the options have no include_total_count"
            },
            {
                fun(Client) ->
                    permitio_role_assignments:list_detailed(Client, #{include_total_count => true})
                end,
                "list_role_assignments_detailed: the options have no include_total_count"
            },
            {
                first(fun permitio_role_assignments:all_detailed/2, #{per_page => 0}),
                "list_role_assignments_detailed: per_page must be an integer from 1"
            },
            {
                assign(#{role => ~"admin", tenant => ~"acme"}),
                "assign_role: assignment needs the field user"
            },
            {
                assign(#{user => ~"ann", role => ~"admin", tenants => ~"acme"}),
                "assign_role: assignment has no field tenants"
            },
            {
                fun(Client) ->
                    permitio_role_assignments:unassign(Client, #{user => ~"ann", role => ~"admin"})
                end,
                "unassign_role: assignment needs the field tenant"
            },
            {
                bulk_assign([?IN_TENANT, #{user => ~"ann"}], #{}),
                "bulk_assign_role: assignments[1] needs the field role"
            },
            {bulk_assign(?IN_TENANT, #{}), "bulk_assign_role: assignments must be a list"},
            {
                bulk_assign([?IN_TENANT], #{missing_users => null}),
                "bulk_assign_role: missing_users is not set. Leave it out"
            },
            {
                bulk_assign([?IN_TENANT], #{missing_users => ignore}),
                "bulk_assign_role: missing_users " ++ Text
            },
            {
                bulk_assign([?IN_TENANT], ~"ignore"),
                "bulk_assign_role: the options must be a map"
            },
            {
                fun(Client) ->
                    permitio_role_assignments:bulk_unassign(Client, [#{role => ~"admin"}])
                end,
                "bulk_unassign_role: assignments[0] needs the field tenant"
            }
        ]
    ].

list(Options) ->
    fun(Client) -> permitio_role_assignments:list(Client, Options) end.

first(All, Options) ->
    fun(Client) -> permitio_pages:next(All(Client, Options)) end.

assign(Assignment) ->
    fun(Client) -> permitio_role_assignments:assign(Client, Assignment) end.

bulk_assign(Assignments, Options) ->
    fun(Client) -> permitio_role_assignments:bulk_assign(Client, Assignments, Options) end.

%% Requests

in_tenant() ->
    #{~"user" => ~"ann", ~"role" => ~"admin", ~"tenant" => ~"acme"}.

on_instance() ->
    #{
        ~"user" => ~"bob",
        ~"role" => ~"editor",
        ~"tenant" => ~"acme",
        ~"resource_instance" => ~"document:doc-1"
    }.

%% Replies

assignment(Role) ->
    (common())#{
        user => ~"bob",
        user_id => ~"2",
        role => Role,
        role_id => ~"3",
        tenant => ~"acme",
        tenant_id => ~"4",
        resource_instance => ~"document:doc-1",
        resource_instance_id => ~"5"
    }.

detailed(Role) ->
    (common())#{
        user => #{
            id => ~"2",
            key => ~"ann",
            email => ~"ann@example.com",
            attributes => #{city => ~"Oslo"}
        },
        role => #{id => ~"3", key => Role, name => ~"Admin"},
        tenant => #{id => ~"4", key => ~"acme", name => ~"Acme"},
        resource_instance => null
    }.

common() ->
    #{
        id => ~"1",
        organization_id => ~"o",
        project_id => ~"p",
        environment_id => ~"e",
        created_at => ~"2026-01-02T03:04:05",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.
