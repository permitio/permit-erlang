-module(permitio_groups_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

%% Groups

list_sends_the_filters_and_the_page_test() ->
    Plan = [{reply, 200, #{data => [group(~"a|b")], total_count => 7, page_count => 2}}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, Page} = permitio_groups:list(Client, #{
            resource => ~"team", search => ~"a b", tenant => ~"acme", page => 2, per_page => 5
        }),
        ?assertMatch(
            #{
                items := [#{group_instance_key := ~"a|b", group_resource_type_key := ~"team"}],
                total_count := 7,
                page_count := 2
            },
            Page
        ),
        ?assertEqual(
            [
                {
                    ~"GET",
                    <<"/v2/schema/p/e/groups/direct?resource=team&search=a%20b&tenant=acme",
                        "&page=2&per_page=5">>,
                    none
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    permitio_fixture:run([page([]), page([])], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_groups:list(Client)),
        ?assertEqual({ok, []}, permitio_pages:to_list(permitio_groups:all(Client))),
        ?assertEqual(
            [
                {~"GET", ~"/v2/schema/p/e/groups/direct?page=1", none},
                {~"GET", ~"/v2/schema/p/e/groups/direct?page=1&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Plan = [page([group(~"a")]), page([group(~"b")]), page([])],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_groups:all(Client, #{tenant => ~"acme"}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Groups} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{group_instance_key := ~"a"}, #{group_instance_key := ~"b"}], Groups),
        Path = ~"/v2/schema/p/e/groups/direct?tenant=acme",
        ?assertEqual(
            [
                {~"GET", <<Path/binary, "&page=1&per_page=100">>, none},
                {~"GET", <<Path/binary, "&page=2&per_page=100">>, none},
                {~"GET", <<Path/binary, "&page=3&per_page=100">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

get_test() ->
    permitio_fixture:run([{reply, 200, group(~"a|b")}], fun(Client, Stub) ->
        {ok, Group} = permitio_groups:get(Client, ~"team:a|b"),
        ?assertMatch(#{id := ~"1", group_instance_key := ~"a|b", group_tenant := ~"acme"}, Group),
        ?assertEqual(
            [{~"GET", ~"/v2/schema/p/e/groups/direct/team%3Aa%7Cb", none}],
            permitio_fixture:sent(Stub)
        )
    end).

create_test() ->
    permitio_fixture:run([{reply, 200, with_members(~"a|b")}], fun(Client, Stub) ->
        {ok, Group} = permitio_groups:create(Client, #{
            group_instance_key => ~"a|b",
            group_resource_type_key => ~"team",
            group_tenant => ~"acme"
        }),
        ?assertMatch(#{group_instance_key := ~"a|b", users := [~"2"]}, Group),
        ?assertEqual(
            [
                {~"POST", ~"/v2/schema/p/e/groups", #{
                    ~"group_instance_key" => ~"a|b",
                    ~"group_resource_type_key" => ~"team",
                    ~"group_tenant" => ~"acme"
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

delete_test() ->
    permitio_fixture:run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_groups:delete(Client, ~"team:a|b")),
        ?assertEqual(
            [{~"DELETE", ~"/v2/schema/p/e/groups/team%3Aa%7Cb", none}], permitio_fixture:sent(Stub)
        )
    end).

%% Users, roles and other groups

%% The user is the first argument and the last part of the path.
assign_and_remove_a_user_test() ->
    Plan = [{reply, 200, with_members(~"a|b")}, {reply, 204, [], ~""}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Assignment = #{tenant => ~"acme"},
        {ok, Group} =
            permitio_groups:assign_user_to_group(Client, ~"ann|x", ~"team:a|b", Assignment),
        ?assertMatch(#{group_instance_key := ~"a|b", users := [~"2"]}, Group),
        ?assertEqual(
            ok, permitio_groups:remove_user_from_group(Client, ~"ann|x", ~"team:a|b", Assignment)
        ),
        Path = ~"/v2/schema/p/e/groups/team%3Aa%7Cb/users/ann%7Cx",
        ?assertEqual(
            [
                {~"PUT", Path, #{~"tenant" => ~"acme"}},
                {~"DELETE", Path, #{~"tenant" => ~"acme"}}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% The PDP container does not serve groups. A view that waits for the PDP can use them, and no
%% change of a group waits.
always_asks_the_api_test() ->
    Scope = #{organization_id => ~"o", project_id => ~"p", environment_id => ~"e"},
    Options = #{facts_via_pdp => true, scope => unset},
    Plan = [{reply, 200, Scope}, {reply, 200, with_members(~"a")}, {reply, 204, [], ~""}],
    permitio_fixture:run(Options, Plan, fun(Client, Stub) ->
        View = permitio:wait_for_sync(Client, {5000, fail}),
        Assignment = #{tenant => ~"acme"},
        {ok, _} = permitio_groups:assign_user_to_group(View, ~"ann", ~"a", Assignment),
        ok = permitio_groups:remove_user_from_group(View, ~"ann", ~"a", Assignment),
        ?assertMatch(
            [
                _,
                {~"PUT", ~"/v2/schema/p/e/groups/a/users/ann", _},
                {~"DELETE", ~"/v2/schema/p/e/groups/a/users/ann", _}
            ],
            permitio_fixture:sent(Stub)
        ),
        ?assertEqual([none, none, none], permitio_fixture:header(Stub, ~"x-wait-timeout"))
    end).

assign_and_remove_a_role_test() ->
    Plan = [{reply, 200, with_members(~"a|b")}, {reply, 204, [], ~""}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, Group} = permitio_groups:assign_role_to_group(Client, ~"team:a|b", role()),
        ?assertMatch(#{assigned_roles := [~"document:report-7#editor"]}, Group),
        ?assertEqual(ok, permitio_groups:remove_role_from_group(Client, ~"team:a|b", role())),
        Path = ~"/v2/schema/p/e/groups/team%3Aa%7Cb/roles",
        Body = #{
            ~"role" => ~"editor",
            ~"resource" => ~"document",
            ~"resource_instance" => ~"report-7",
            ~"tenant" => ~"acme"
        },
        ?assertEqual(
            [{~"POST", Path, Body}, {~"DELETE", Path, Body}], permitio_fixture:sent(Stub)
        )
    end).

%% The group that joins is in the path, and the group that it joins in the body.
join_and_leave_a_group_test() ->
    Plan = [{reply, 200, with_members(~"backend")}, {reply, 204, [], ~""}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Engineering = #{group_instance_key => ~"engineering"},
        {ok, Group} = permitio_groups:join_group(Client, ~"team:backend", Engineering),
        ?assertMatch(#{group_instance_key := ~"backend"}, Group),
        ?assertEqual(ok, permitio_groups:leave_group(Client, ~"team:backend", Engineering)),
        Path = ~"/v2/schema/p/e/groups/team%3Abackend/assign_group",
        Body = #{~"group_instance_key" => ~"engineering"},
        ?assertEqual(
            [{~"PUT", Path, Body}, {~"DELETE", Path, Body}], permitio_fixture:sent(Stub)
        )
    end).

lists_of_a_group_test_() ->
    Part = #{id => ~"1", key => ~"x"},
    [
        {atom_to_list(List), fun() ->
            Plan = [page([Item]), page([]), page([Item]), page([]), page([])],
            permitio_fixture:run(Plan, fun(Client, Stub) ->
                {ok, #{items := [Read]}} = permitio_groups:List(Client, ~"team:a|b", #{
                    page => 2, per_page => 5
                }),
                ?assertEqual(Item, maps:with(maps:keys(Item), Read)),
                {ok, #{items := []}} = permitio_groups:List(Client, ~"team:a|b"),
                Iterator = permitio_groups:All(Client, ~"team:a|b", #{per_page => 5}),
                ?assertEqual({ok, [Read]}, permitio_pages:to_list(Iterator)),
                ?assertEqual(
                    {ok, []}, permitio_pages:to_list(permitio_groups:All(Client, ~"team:a|b"))
                ),
                Path = <<"/v2/schema/p/e/groups/team%3Aa%7Cb/", Last/binary, "?page=">>,
                ?assertEqual(
                    [
                        {~"GET", <<Path/binary, Query/binary>>, none}
                     || Query <- [
                            ~"2&per_page=5",
                            ~"1",
                            ~"1&per_page=5",
                            ~"2&per_page=5",
                            ~"1&per_page=100"
                        ]
                    ],
                    permitio_fixture:sent(Stub)
                )
            end)
        end}
     || {List, All, Last, Item} <- [
            {list_users, all_users, ~"users", Part},
            {list_roles, all_roles, ~"roles", #{
                key => ~"editor", resource => Part, resource_instance => Part
            }},
            {list_children, all_children, ~"children", group(~"engineering")},
            {list_parents, all_parents, ~"parents", group(~"frontend")}
        ]
    ].

%% What is sent again

sends_again_only_what_is_safe_test_() ->
    Options = #{max_retries => 1, max_backoff => 0},
    [
        {Title, fun() ->
            Plan = [{reply, 503, #{}} | [{reply, 200, with_members(~"a")} || Result =:= ok]],
            permitio_fixture:run(Options, Plan, fun(Client, _) ->
                case Result of
                    ok -> ?assertMatch({ok, _}, Call(Client));
                    error -> ?assertMatch({error, #{status := 503}}, Call(Client))
                end
            end)
        end}
     || {Title, Result, Call} <- [
            {"a role that the group has already", ok, fun(Client) ->
                permitio_groups:assign_role_to_group(Client, ~"a", role())
            end},
            %% The API answers 409 the second time, which would look like a conflict.
            {"a group that may have joined already", error, fun(Client) ->
                permitio_groups:join_group(Client, ~"a", #{group_instance_key => ~"b"})
            end}
        ]
    ].

%% What is refused, before a request is sent

refuses_test_() ->
    Text = "must be text as a binary, such as ~\"alice\"",
    Tenant = #{tenant => ~"acme"},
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
            {list(#{group => ~"a"}), "list_direct_group: the options have no group"},
            {
                list(#{resource => ~" "}),
                "list_direct_group: resource is blank. Give a value, or leave it out"
            },
            {
                list(#{tenant => undefined}),
                "list_direct_group: tenant is not set. Leave it out"
            },
            {
                fun(Client) -> permitio_groups:get(Client, "support") end,
                "get_direct_group: group_instance_key " ++ Text
            },
            {
                fun(Client) -> permitio_groups:create(Client, #{key => ~"a"}) end,
                "create_group: group has no field key"
            },
            {
                fun(Client) ->
                    permitio_groups:create(Client, #{group_instance_key => ~"a"})
                end,
                "create_group: group needs the field group_tenant"
            },
            {
                fun(Client) ->
                    permitio_groups:assign_user_to_group(Client, ~"a", ~"b", #{})
                end,
                "assign_user_to_group: assignment needs the field tenant"
            },
            {
                fun(Client) ->
                    permitio_groups:assign_user_to_group(Client, ~"a/b", ~"c", Tenant)
                end,
                "assign_user_to_group: user_id has a slash or a control character"
            },
            {
                fun(Client) ->
                    permitio_groups:remove_user_from_group(Client, ~"a", ~"b", ~"acme")
                end,
                "remove_user_from_group: assignment must be a map"
            },
            {
                fun(Client) ->
                    permitio_groups:assign_role_to_group(
                        Client, ~"a", maps:remove(resource_instance, role())
                    )
                end,
                "assign_role_to_group: role needs the field resource_instance"
            },
            {
                fun(Client) -> permitio_groups:remove_role_from_group(Client, ~"a", ~"b") end,
                "remove_role_from_group: role must be a map"
            },
            {
                fun(Client) -> permitio_groups:join_group(Client, ~"a", ~"b") end,
                "assign_group_to_group: group must be a map"
            },
            {
                fun(Client) ->
                    permitio_groups:leave_group(Client, ~"a", #{group_instance_key => null})
                end,
                "remove_group_from_group: group.group_instance_key cannot be null here. It needs "
                "a value"
            },
            {
                fun(Client) ->
                    permitio_groups:list_users(Client, ~"a", #{search => ~"b"})
                end,
                "list_group_users: the options have no search"
            },
            {
                fun(Client) ->
                    permitio_pages:next(permitio_groups:all_roles(Client, ~" "))
                end,
                "list_group_roles: group_instance_key is blank"
            }
        ]
    ].

list(Options) ->
    fun(Client) -> permitio_groups:list(Client, Options) end.

role() ->
    #{
        role => ~"editor",
        resource => ~"document",
        resource_instance => ~"report-7",
        tenant => ~"acme"
    }.

%% Replies

page(Items) ->
    {reply, 200, #{data => Items}}.

group(Key) ->
    (common(Key))#{id => ~"1"}.

with_members(Key) ->
    (common(Key))#{users => [~"2"], assigned_roles => [~"document:report-7#editor"]}.

common(Key) ->
    #{group_instance_key => Key, group_resource_type_key => ~"team", group_tenant => ~"acme"}.
