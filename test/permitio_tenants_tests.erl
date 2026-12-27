-module(permitio_tenants_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

-define(VIA_PDP, #{facts_via_pdp => true, scope => unset}).

%% Tenants

list_sends_the_filters_and_the_page_test() ->
    Plan = [{reply, 200, #{data => [tenant(~"acme")], total_count => 7}}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, Page} = permitio_tenants:list(Client, #{
            search => ~"a&b",
            attributes => #{tier => ~"gold", ~"seats" => 10},
            include_total_count => true,
            page => 2,
            per_page => 5
        }),
        ?assertMatch(#{items := [#{key := ~"acme"}], total_count := 7, page_count := null}, Page),
        ?assertEqual(
            [
                {
                    ~"GET",
                    <<"/v2/facts/p/e/tenants?search=a%26b&attr_seats=10&attr_tier=gold",
                        "&include_total_count=true&page=2&per_page=5">>,
                    none
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    Plan = [{reply, 200, []}, {reply, 200, []}, items([]), items([])],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        %% Without the total count the API sends a list and not an object.
        ?assertEqual(
            {ok, #{items => [], total_count => null, page_count => null}},
            permitio_tenants:list(Client)
        ),
        ?assertEqual({ok, []}, permitio_pages:to_list(permitio_tenants:all(Client))),
        ?assertMatch(
            {ok, #{items := []}}, permitio_tenants:list_tenant_users(Client, ~"acme")
        ),
        ?assertEqual(
            {ok, []}, permitio_pages:to_list(permitio_tenants:all_tenant_users(Client, ~"acme"))
        ),
        ?assertEqual(
            [
                {~"GET", ~"/v2/facts/p/e/tenants?page=1", none},
                {~"GET", ~"/v2/facts/p/e/tenants?page=1&per_page=100", none},
                {~"GET", ~"/v2/facts/p/e/tenants/acme/users?page=1", none},
                {~"GET", ~"/v2/facts/p/e/tenants/acme/users?page=1&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Plan = [{reply, 200, [tenant(~"a")]}, {reply, 200, [tenant(~"b")]}, {reply, 200, []}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_tenants:all(Client, #{attributes => #{active => true}}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Tenants} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{key := ~"a"}, #{key := ~"b"}], Tenants),
        ?assertEqual(
            [
                {~"GET", ~"/v2/facts/p/e/tenants?attr_active=true&page=1&per_page=100", none},
                {~"GET", ~"/v2/facts/p/e/tenants?attr_active=true&page=2&per_page=100", none},
                {~"GET", ~"/v2/facts/p/e/tenants?attr_active=true&page=3&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

get_hides_the_attributes_test() ->
    Reply = (tenant(~"a|b"))#{attributes => #{city => ~"Oslo"}},
    permitio_fixture:run([{reply, 200, Reply}], fun(Client, Stub) ->
        {ok, #{attributes := Attributes, description := null} = Tenant} =
            permitio_tenants:get(Client, ~"a|b"),
        ?assertEqual(#{~"city" => ~"Oslo"}, Attributes()),
        ?assertEqual(nomatch, re:run(io_lib:format("~tp", [Tenant]), "Oslo")),
        ?assertEqual(
            [{~"GET", ~"/v2/facts/p/e/tenants/a%7Cb", none}], permitio_fixture:sent(Stub)
        )
    end).

create_test() ->
    permitio_fixture:run([{reply, 200, tenant(~"acme")}], fun(Client, Stub) ->
        {ok, Tenant} = permitio_tenants:create(Client, #{
            key => ~"acme", name => ~"Acme", attributes => #{tier => ~"gold"}
        }),
        ?assertMatch(#{key := ~"acme", name := ~"Acme"}, Tenant),
        ?assertEqual(
            [
                {~"POST", ~"/v2/facts/p/e/tenants", #{
                    ~"key" => ~"acme",
                    ~"name" => ~"Acme",
                    ~"attributes" => #{~"tier" => ~"gold"}
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

update_clears_a_field_test() ->
    permitio_fixture:run([{reply, 200, tenant(~"a|b")}], fun(Client, Stub) ->
        {ok, Tenant} = permitio_tenants:update(Client, ~"a|b", #{
            name => ~"Acme", description => null
        }),
        ?assertMatch(#{key := ~"a|b", description := null}, Tenant),
        ?assertEqual(
            [
                {~"PATCH", ~"/v2/facts/p/e/tenants/a%7Cb", #{
                    ~"name" => ~"Acme", ~"description" => null
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

delete_test() ->
    permitio_fixture:run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_tenants:delete(Client, ~"a|b")),
        ?assertEqual(
            [{~"DELETE", ~"/v2/facts/p/e/tenants/a%7Cb", none}], permitio_fixture:sent(Stub)
        )
    end).

%% The users of a tenant

list_tenant_users_sends_the_filters_and_the_page_test() ->
    Plan = [{reply, 200, #{data => [user(~"ann")], total_count => 7}}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, Page} = permitio_tenants:list_tenant_users(Client, ~"a|b", #{
            search => ~"a b",
            role => ~"",
            include_resource_instance_roles => true,
            page => 2,
            per_page => 5
        }),
        ?assertMatch(#{items := [#{key := ~"ann"}], total_count := 7, page_count := null}, Page),
        ?assertEqual(
            [
                {
                    ~"GET",
                    <<"/v2/facts/p/e/tenants/a%7Cb/users?search=a%20b&role=",
                        "&include_resource_instance_roles=true&page=2&per_page=5">>,
                    none
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_tenant_users_reads_page_after_page_test() ->
    Plan = [items([user(~"a")]), items([user(~"b")]), items([])],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_tenants:all_tenant_users(Client, ~"a|b", #{role => ~"admin"}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Users} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{key := ~"a"}, #{key := ~"b"}], Users),
        Path = ~"/v2/facts/p/e/tenants/a%7Cb/users?role=admin",
        ?assertEqual(
            [
                {~"GET", <<Path/binary, "&page=1&per_page=100">>, none},
                {~"GET", <<Path/binary, "&page=2&per_page=100">>, none},
                {~"GET", <<Path/binary, "&page=3&per_page=100">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

add_user_test() ->
    permitio_fixture:run([{reply, 200, user(~"ann")}], fun(Client, Stub) ->
        {ok, User} = permitio_tenants:add_user(Client, ~"a|b", #{
            key => ~"ann", role_assignments => [#{role => ~"admin", tenant => ~"other"}]
        }),
        ?assertMatch(#{key := ~"ann", email := null}, User),
        ?assertEqual(
            [
                {~"POST", ~"/v2/facts/p/e/tenants/a%7Cb/users", #{
                    ~"key" => ~"ann",
                    ~"role_assignments" => [#{~"role" => ~"admin", ~"tenant" => ~"other"}]
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

remove_user_test() ->
    permitio_fixture:run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_tenants:remove_user(Client, ~"a|b", ~"c d")),
        ?assertEqual(
            [{~"DELETE", ~"/v2/facts/p/e/tenants/a%7Cb/users/c%20d", none}],
            permitio_fixture:sent(Stub)
        )
    end).

%% Several tenants

bulk_calls_test() ->
    permitio_fixture:run([{reply, 200, #{}}, {reply, 200, #{}}], fun(Client, Stub) ->
        Tenants = [
            #{key => ~"a", name => ~"A", description => ~"The first"}, #{key => ~"b", name => ~"B"}
        ],
        ?assertEqual(ok, permitio_tenants:bulk_create(Client, Tenants)),
        ?assertEqual(ok, permitio_tenants:bulk_delete(Client, [~"a", ~"b"])),
        ?assertEqual(
            [
                {~"POST", ~"/v2/facts/p/e/bulk/tenants", #{
                    ~"operations" => [
                        #{~"key" => ~"a", ~"name" => ~"A", ~"description" => ~"The first"},
                        #{~"key" => ~"b", ~"name" => ~"B"}
                    ]
                }},
                {~"DELETE", ~"/v2/facts/p/e/bulk/tenants", #{~"idents" => [~"a", ~"b"]}}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% What waits

create_can_wait_for_the_pdp_test() ->
    permitio_fixture:run(?VIA_PDP, [{reply, 200, tenant(~"acme")}], fun(Client, Stub) ->
        View = permitio:wait_for_sync(Client, {1500, fail}),
        {ok, _} = permitio_tenants:create(View, #{key => ~"acme", name => ~"Acme"}),
        ?assertMatch([{~"POST", ~"/facts/tenants", _}], permitio_fixture:sent(Stub)),
        ?assertEqual([~"1.5"], permitio_fixture:header(Stub, ~"x-wait-timeout")),
        ?assertEqual([~"fail"], permitio_fixture:header(Stub, ~"x-timeout-policy"))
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
            {list(#{key => ~"a"}), "list_tenants: the options have no key"},
            {
                list(#{~"search" => ~"a"}),
                "list_tenants: the options need the atom search as a key, not a text"
            },
            {list(#{search => null}), "list_tenants: search is not set. Leave it out"},
            {
                list(#{attributes => #{}}),
                "list_tenants: attributes must be a map with at least one attribute"
            },
            {
                list(#{attributes => #{tier => null}}),
                "list_tenants: attributes has a value that is no text, number or boolean"
            },
            {
                list(#{include_total_count => ~"true"}),
                "list_tenants: include_total_count must be true or false"
            },
            {
                %% An iterator does not end by a count, so it never asks for one.
                fun(Client) ->
                    permitio_pages:next(
                        permitio_tenants:all(Client, #{include_total_count => true})
                    )
                end,
                "list_tenants: the options have no include_total_count"
            },
            {
                fun(Client) -> permitio_tenants:get(Client, "acme") end,
                "get_tenant: tenant_id " ++ Text
            },
            {
                fun(Client) -> permitio_tenants:create(Client, #{key => ~"acme"}) end,
                "create_tenant: tenant needs the field name"
            },
            {
                fun(Client) ->
                    permitio_tenants:create(Client, #{
                        key => ~"acme", name => ~"Acme", description => null
                    })
                end,
                "create_tenant: tenant.description cannot be null here. Leave the field out"
            },
            {
                fun(Client) -> permitio_tenants:update(Client, ~"acme", #{key => ~"new"}) end,
                "update_tenant: update has no field key"
            },
            {
                fun(Client) -> permitio_tenants:update(Client, ~"acme", #{name => null}) end,
                "update_tenant: update.name cannot be null here. Leave the field out"
            },
            {
                fun(Client) -> permitio_tenants:delete(Client, ~"a/b") end,
                "delete_tenant: tenant_id has a slash or a control character"
            },
            {tenant_users(~" ", #{}), "list_tenant_users: tenant_id is blank"},
            {
                tenant_users(~"acme", #{tenant => ~"other"}),
                "list_tenant_users: the options have no tenant"
            },
            {
                tenant_users(~"acme", #{role => undefined}),
                "list_tenant_users: role is not set. Leave it out"
            },
            {
                fun(Client) -> permitio_tenants:add_user(Client, ~"acme", ~"alice") end,
                "add_user_to_tenant: user must be a map"
            },
            {
                fun(Client) -> permitio_tenants:remove_user(Client, ~"acme", null) end,
                "delete_tenant_user: user_id " ++ Text
            },
            {
                fun(Client) -> permitio_tenants:bulk_create(Client, [#{key => ~"a"}]) end,
                "bulk_create_tenants: tenants[0] needs the field name"
            },
            {
                fun(Client) -> permitio_tenants:bulk_delete(Client, [~"a", b]) end,
                "bulk_delete_tenants: tenants[1] " ++ Text
            }
        ]
    ].

list(Options) ->
    fun(Client) -> permitio_tenants:list(Client, Options) end.

tenant_users(Tenant, Options) ->
    fun(Client) -> permitio_tenants:list_tenant_users(Client, Tenant, Options) end.

%% Replies

items(Items) ->
    {reply, 200, #{data => Items}}.

tenant(Key) ->
    (common())#{key => Key, name => ~"Acme", last_action_at => ~"2026-01-02T03:04:05Z"}.

user(Key) ->
    (common())#{key => Key}.

common() ->
    #{
        id => ~"1",
        organization_id => ~"o",
        project_id => ~"p",
        environment_id => ~"e",
        created_at => ~"2026-01-02T03:04:05",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.
