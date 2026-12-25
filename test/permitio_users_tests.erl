-module(permitio_users_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

-define(VIA_PDP, #{facts_via_pdp => true, scope => unset}).

%% Users

list_sends_the_filters_and_the_page_test() ->
    Plan = [{reply, 200, #{data => [user(~"a|b")], total_count => 7}}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, Page} = permitio_users:list(Client, #{
            search => ~"a b",
            search_operator => ~"startswith",
            role => ~"admin",
            include_resource_instance_roles => true,
            page => 2,
            per_page => 5
        }),
        ?assertMatch(#{items := [#{key := ~"a|b"}], total_count := 7, page_count := null}, Page),
        ?assertEqual(
            [
                {
                    ~"GET",
                    <<"/v2/facts/p/e/users?search=a%20b&search_operator=startswith&role=admin",
                        "&include_resource_instance_roles=true&page=2&per_page=5">>,
                    none
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    permitio_fixture:run([users([]), users([])], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_users:list(Client)),
        ?assertEqual({ok, []}, permitio_pages:to_list(permitio_users:all(Client))),
        ?assertEqual(
            [
                {~"GET", ~"/v2/facts/p/e/users?page=1", none},
                {~"GET", ~"/v2/facts/p/e/users?page=1&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Plan = [users([user(~"a")]), users([user(~"b")]), users([])],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_users:all(Client, #{role => ~"admin"}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Users} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{key := ~"a"}, #{key := ~"b"}], Users),
        ?assertEqual(
            [
                {~"GET", ~"/v2/facts/p/e/users?role=admin&page=1&per_page=100", none},
                {~"GET", ~"/v2/facts/p/e/users?role=admin&page=2&per_page=100", none},
                {~"GET", ~"/v2/facts/p/e/users?role=admin&page=3&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

get_hides_the_personal_data_test() ->
    Reply = (user(~"a|b"))#{email => ~"ann@example.com", attributes => #{city => ~"Oslo"}},
    permitio_fixture:run([{reply, 200, Reply}], fun(Client, Stub) ->
        {ok, #{email := Email, first_name := null} = User} = permitio_users:get(Client, ~"a|b"),
        ?assertEqual(~"ann@example.com", Email()),
        Printed = io_lib:format("~tp", [User]),
        ?assertEqual(nomatch, re:run(Printed, "ann@example|Oslo")),
        ?assertEqual(
            [{~"GET", ~"/v2/facts/p/e/users/a%7Cb", none}], permitio_fixture:sent(Stub)
        )
    end).

create_takes_the_hidden_values_of_another_user_test() ->
    Reply = (user(~"a"))#{email => ~"ann@example.com", attributes => #{city => ~"Oslo"}},
    permitio_fixture:run([{reply, 200, Reply}, {reply, 201, Reply}], fun(Client, Stub) ->
        {ok, User} = permitio_users:get(Client, ~"a"),
        Copy = maps:with([email, attributes], User),
        {ok, Created} = permitio_users:create(Client, Copy#{
            key => ~"b",
            role_assignments => [#{role => ~"admin", tenant => ~"acme"}]
        }),
        ?assertMatch(#{key := ~"a"}, Created),
        ?assertEqual(
            {~"POST", ~"/v2/facts/p/e/users", #{
                ~"key" => ~"b",
                ~"email" => ~"ann@example.com",
                ~"attributes" => #{~"city" => ~"Oslo"},
                ~"role_assignments" => [#{~"role" => ~"admin", ~"tenant" => ~"acme"}]
            }},
            lists:last(permitio_fixture:sent(Stub))
        )
    end).

update_clears_a_field_test() ->
    permitio_fixture:run([{reply, 200, user(~"a|b")}], fun(Client, Stub) ->
        {ok, User} = permitio_users:update(Client, ~"a|b", #{
            first_name => ~"Ann", last_name => null
        }),
        ?assertMatch(#{key := ~"a|b", last_name := null}, User),
        ?assertEqual(
            [
                {~"PATCH", ~"/v2/facts/p/e/users/a%7Cb", #{
                    ~"first_name" => ~"Ann", ~"last_name" => null
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

sync_tells_whether_the_user_is_new_test() ->
    Plan = [{reply, 201, user(~"a|b")}, {reply, 200, user(~"a|b")}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        %% The attribute with the same name must not become the key in the path.
        User = #{key => ~"a|b", attributes => #{key => ~"other"}},
        ?assertMatch(
            {ok, #{user := #{key := ~"a|b"}, created := true}}, permitio_users:sync(Client, User)
        ),
        ?assertMatch(
            {ok, #{user := #{key := ~"a|b"}, created := false}}, permitio_users:sync(Client, User)
        ),
        Request =
            {~"PUT", ~"/v2/facts/p/e/users/a%7Cb", #{
                ~"key" => ~"a|b", ~"attributes" => #{~"key" => ~"other"}
            }},
        ?assertEqual([Request, Request], permitio_fixture:sent(Stub))
    end).

%% An application can use the email as the key, and a reply has it as a hidden value.
takes_a_hidden_value_as_the_key_of_a_user_test() ->
    Reply = {reply, 200, (user(~"ann@example.com"))#{email => ~"ann@example.com"}},
    permitio_fixture:run([Reply, Reply, Reply, {reply, 200, []}], fun(Client, Stub) ->
        {ok, #{email := Email}} = permitio_users:get(Client, ~"1"),
        ?assertMatch({ok, _}, permitio_users:sync(Client, #{key => Email, email => Email})),
        ?assertMatch({ok, _}, permitio_users:get(Client, Email)),
        Roles = permitio_users:get_assigned_roles(Client, Email),
        ?assertEqual({ok, []}, permitio_pages:to_list(Roles)),
        Path = ~"/v2/facts/p/e/users/ann%40example.com",
        ?assertEqual(
            [
                {~"PUT", Path, #{~"key" => ~"ann@example.com", ~"email" => ~"ann@example.com"}},
                {~"GET", Path, none},
                {
                    ~"GET",
                    <<"/v2/facts/p/e/role_assignments?user=ann%40example.com",
                        "&page=1&per_page=1000">>,
                    none
                }
            ],
            tl(permitio_fixture:sent(Stub))
        )
    end).

delete_test() ->
    permitio_fixture:run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_users:delete(Client, ~"a|b")),
        ?assertEqual(
            [{~"DELETE", ~"/v2/facts/p/e/users/a%7Cb", none}], permitio_fixture:sent(Stub)
        )
    end).

%% Roles

assign_role_test() ->
    permitio_fixture:run([{reply, 201, assignment(~"admin")}], fun(Client, Stub) ->
        {ok, Assignment} = permitio_users:assign_role(Client, ~"a|b", #{
            role => ~"admin", tenant => ~"acme"
        }),
        ?assertMatch(#{role := ~"admin", tenant := ~"acme", resource_instance := null}, Assignment),
        ?assertEqual(
            [
                {~"POST", ~"/v2/facts/p/e/users/a%7Cb/roles", #{
                    ~"role" => ~"admin", ~"tenant" => ~"acme"
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

unassign_role_test() ->
    permitio_fixture:run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        Role = #{role => ~"admin", tenant => ~"acme"},
        ?assertEqual(ok, permitio_users:unassign_role(Client, ~"a|b", Role)),
        ?assertEqual(
            [
                {~"DELETE", ~"/v2/facts/p/e/users/a%7Cb/roles", #{
                    ~"role" => ~"admin", ~"tenant" => ~"acme"
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

get_assigned_roles_reads_page_after_page_test() ->
    Plan = [
        {reply, 200, [assignment(~"admin")]},
        {reply, 200, [assignment(~"viewer")]},
        {reply, 200, []}
    ],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_users:get_assigned_roles(Client, ~"a|b", #{tenant => ~"acme"}),
        {ok, Assignments} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{role := ~"admin"}, #{role := ~"viewer"}], Assignments),
        Path = ~"/v2/facts/p/e/role_assignments?user=a%7Cb&tenant=acme",
        ?assertEqual(
            [
                {~"GET", <<Path/binary, "&page=1&per_page=1000">>, none},
                {~"GET", <<Path/binary, "&page=2&per_page=1000">>, none},
                {~"GET", <<Path/binary, "&page=3&per_page=1000">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% A view that waits for the PDP can call it too, because it does not use the PDP.
get_assigned_roles_always_asks_the_api_test() ->
    Scope = #{organization_id => ~"o", project_id => ~"p", environment_id => ~"e"},
    permitio_fixture:run(?VIA_PDP, [{reply, 200, Scope}, {reply, 200, []}], fun(Client, Stub) ->
        View = permitio:wait_for_sync(Client, 5000),
        Iterator = permitio_users:get_assigned_roles(View, ~"a"),
        ?assertEqual({ok, []}, permitio_pages:to_list(Iterator)),
        ?assertEqual(
            {~"GET", ~"/v2/facts/p/e/role_assignments?user=a&page=1&per_page=1000", none},
            lists:last(permitio_fixture:sent(Stub))
        ),
        ?assertEqual([none, none], permitio_fixture:header(Stub, ~"x-wait-timeout"))
    end).

%% Several users

bulk_calls_test() ->
    Reply = {reply, 200, #{}},
    permitio_fixture:run([Reply, Reply, Reply], fun(Client, Stub) ->
        Users = [#{key => ~"a", first_name => ~"Ann"}, #{key => ~"b"}],
        ?assertEqual(ok, permitio_users:bulk_create(Client, Users)),
        ?assertEqual(ok, permitio_users:bulk_replace(Client, Users)),
        ?assertEqual(ok, permitio_users:bulk_delete(Client, [~"a", ~"b"])),
        Sent = [#{~"key" => ~"a", ~"first_name" => ~"Ann"}, #{~"key" => ~"b"}],
        ?assertEqual(
            [
                {~"POST", ~"/v2/facts/p/e/bulk/users", #{~"operations" => Sent}},
                {~"PUT", ~"/v2/facts/p/e/bulk/users", #{~"operations" => Sent}},
                {~"DELETE", ~"/v2/facts/p/e/bulk/users", #{~"idents" => [~"a", ~"b"]}}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% What is sent again, and what waits

sends_again_only_what_is_safe_test_() ->
    Options = #{max_retries => 1, max_backoff => 0},
    Assign = fun(Role) ->
        fun(Client) ->
            permitio_users:assign_role(Client, ~"a", #{role => Role, tenant => ~"acme"})
        end
    end,
    [
        {Title, fun() ->
            Plan = [{reply, First, #{}} | [{reply, 200, Second} || Second =/= none]],
            permitio_fixture:run(Options, Plan, fun(Client, _) ->
                case {Second, Call(Client)} of
                    {none, Result} -> ?assertMatch({error, #{status := First}}, Result);
                    {_, Result} -> ?assertMatch({ok, _}, Result)
                end
            end)
        end}
     || {Title, Call, First, Second} <- [
            {"another call creates the user at the same moment",
                fun(Client) -> permitio_users:sync(Client, #{key => ~"a"}) end, 409, user(~"a")},
            {"the API returns an assignment that is there", Assign(~"admin"), 503,
                assignment(~"admin")},
            %% The API answers 409 the second time, which would look like a conflict.
            {"the API refuses the same membership of a tenant twice",
                Assign(~"__role_tenant_association"), 503, none},
            {"the first request may have created the user",
                fun(Client) -> permitio_users:create(Client, #{key => ~"a"}) end, 503, none}
        ]
    ].

%% MIGRATION.md and the docs of sync/2 say so.
sync_after_a_lost_reply_says_that_the_user_is_not_new_test() ->
    Options = #{max_retries => 1, max_backoff => 0},
    Plan = [drop, {reply, 200, user(~"a")}],
    permitio_fixture:run(Options, Plan, fun(Client, Stub) ->
        ?assertMatch({ok, #{created := false}}, permitio_users:sync(Client, #{key => ~"a"})),
        ?assertMatch([{~"PUT", _, _}, {~"PUT", _, _}], permitio_fixture:sent(Stub))
    end).

changes_of_one_user_can_wait_for_the_pdp_test() ->
    User = {reply, 200, user(~"a")},
    Plan = [User, User, User, {reply, 200, assignment(~"admin")}, {reply, 204, [], ~""}],
    permitio_fixture:run(?VIA_PDP, Plan, fun(Client, Stub) ->
        View = permitio:wait_for_sync(Client, {1500, fail}),
        Role = #{role => ~"admin", tenant => ~"acme"},
        {ok, _} = permitio_users:create(View, #{key => ~"a"}),
        {ok, _} = permitio_users:update(View, ~"a", #{}),
        {ok, _} = permitio_users:sync(View, #{key => ~"a"}),
        {ok, _} = permitio_users:assign_role(View, ~"a", Role),
        ok = permitio_users:unassign_role(View, ~"a", Role),
        ?assertMatch(
            [
                {~"POST", ~"/facts/users", _},
                {~"PATCH", ~"/facts/users/a", _},
                {~"PUT", ~"/facts/users/a", _},
                {~"POST", ~"/facts/users/a/roles", _},
                {~"DELETE", ~"/facts/users/a/roles", _}
            ],
            permitio_fixture:sent(Stub)
        ),
        ?assertEqual(
            lists:duplicate(5, ~"1.5"), permitio_fixture:header(Stub, ~"x-wait-timeout")
        ),
        ?assertEqual(
            lists:duplicate(5, ~"fail"), permitio_fixture:header(Stub, ~"x-timeout-policy")
        )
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
            {list(#{rol => ~"admin"}), "list_users: the options have no rol"},
            {
                list(#{~"role" => ~"admin"}),
                "list_users: the options need the atom role as a key, not a text"
            },
            {list(#{role => undefined}), "list_users: role is not set. Leave it out"},
            {fun(Client) -> permitio_users:get(Client, "alice") end, "get_user: user_id " ++ Text},
            {
                fun(Client) -> permitio_users:create(Client, #{key => ~"a", emial => ~"b"}) end,
                "create_user: user has no field emial"
            },
            {
                fun(Client) -> permitio_users:create(Client, #{key => "alice"}) end,
                "create_user: user.key " ++ Text
            },
            {
                fun(Client) -> permitio_users:update(Client, ~"a", #{email => undefined}) end,
                "update_user: update.email is undefined. Leave the field out, or use null to "
                "clear it"
            },
            {
                fun(Client) -> permitio_users:sync(Client, #{email => ~"a@example.com"}) end,
                "replace_user: user needs the field key"
            },
            {
                fun(Client) -> permitio_users:sync(Client, #{key => ~"a/b"}) end,
                "replace_user: user_id has a slash or a control character"
            },
            {
                fun(Client) -> permitio_users:assign_role(Client, ~"a", #{tenant => ~"acme"}) end,
                "assign_role_to_user: role needs the field role"
            },
            {
                fun(Client) -> permitio_users:unassign_role(Client, ~"a", #{role => ~"admin"}) end,
                "unassign_role_from_user: role needs the field tenant"
            },
            {
                fun(Client) -> permitio_users:bulk_create(Client, [#{key => ~"a"}, #{}]) end,
                "bulk_create_users: users[1] needs the field key"
            },
            {
                fun(Client) -> permitio_users:bulk_delete(Client, ~"a") end,
                "bulk_delete_users: users must be a list"
            },
            {assigned_roles(null, #{}), "list_role_assignments: user " ++ Text},
            {
                assigned_roles(~"a", #{tenant => undefined}),
                "list_role_assignments: tenant is not set. Leave it out"
            },
            {
                assigned_roles(~"a", #{user => ~"b"}),
                "list_role_assignments: options has no field user"
            },
            {assigned_roles(~"a", ~"acme"), "list_role_assignments: options must be a map"}
        ]
    ].

list(Options) ->
    fun(Client) -> permitio_users:list(Client, Options) end.

assigned_roles(User, Options) ->
    fun(Client) ->
        permitio_pages:next(permitio_users:get_assigned_roles(Client, User, Options))
    end.

%% Replies

users(Users) ->
    {reply, 200, #{data => Users}}.

user(Key) ->
    (common())#{key => Key}.

assignment(Role) ->
    (common())#{
        user => ~"a|b",
        user_id => ~"2",
        role => Role,
        role_id => ~"3",
        tenant => ~"acme",
        tenant_id => ~"4"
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
