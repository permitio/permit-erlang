-module(permitio_resource_instances_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

%% Lists

list_sends_the_filters_and_the_page_test() ->
    permitio_fixture:run([{reply, 200, [instance(~"doc-1")]}], fun(Client, Stub) ->
        {ok, Page} = permitio_resource_instances:list(Client, #{
            resource => ~"document",
            search => [~"doc-1", ~"c&d"],
            tenant => ~"a b",
            page => 2,
            per_page => 5
        }),
        ?assertMatch(#{items := [#{key := ~"doc-1"}], total_count := null}, Page),
        ?assertEqual(
            [
                {
                    ~"GET",
                    <<"/v2/facts/p/e/resource_instances?resource=document&search=doc-1",
                        "&search=c%26d&tenant=a%20b&page=2&per_page=5">>,
                    none
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

list_detailed_returns_the_relationships_test() ->
    Parent = #{subject => ~"folder:f1", relation => ~"parent", object => ~"document:doc-1"},
    Instance = (instance(~"doc-1"))#{relationships => [Parent]},
    Plan = [{reply, 200, #{data => [Instance], total_count => 7}}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, #{items := [Read], total_count := Total}} =
            permitio_resource_instances:list_detailed(Client, #{
                search => ~"doc-1", tenant => ~"acme", per_page => 1
            }),
        ?assertEqual(7, Total),
        ?assertEqual(
            [#{subject => ~"folder:f1", relation => ~"parent", object_key => ~"document:doc-1"}],
            map_get(relationships, Read)
        ),
        ?assertEqual(
            [
                {
                    ~"GET",
                    <<"/v2/facts/p/e/resource_instances/detailed?search=doc-1&tenant=acme",
                        "&page=1&per_page=1">>,
                    none
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    Plan = [{reply, 200, []}, {reply, 200, []}, details([]), details([])],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_resource_instances:list(Client)),
        ?assertEqual({ok, []}, permitio_pages:to_list(permitio_resource_instances:all(Client))),
        ?assertMatch({ok, #{items := []}}, permitio_resource_instances:list_detailed(Client)),
        ?assertEqual(
            {ok, []}, permitio_pages:to_list(permitio_resource_instances:all_detailed(Client))
        ),
        Path = ~"/v2/facts/p/e/resource_instances",
        ?assertEqual(
            [
                {~"GET", <<Path/binary, "?page=1">>, none},
                {~"GET", <<Path/binary, "?page=1&per_page=100">>, none},
                {~"GET", <<Path/binary, "/detailed?page=1">>, none},
                {~"GET", <<Path/binary, "/detailed?page=1&per_page=100">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Plan = [{reply, 200, [instance(~"a")]}, {reply, 200, [instance(~"b")]}, {reply, 200, []}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_resource_instances:all(Client, #{resource => ~"document"}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Instances} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{key := ~"a"}, #{key := ~"b"}], Instances),
        Path = ~"/v2/facts/p/e/resource_instances?resource=document",
        ?assertEqual(
            [
                {~"GET", <<Path/binary, "&page=1&per_page=100">>, none},
                {~"GET", <<Path/binary, "&page=2&per_page=100">>, none},
                {~"GET", <<Path/binary, "&page=3&per_page=100">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_detailed_reads_page_after_page_test() ->
    Instances = [(instance(Key))#{relationships => []} || Key <- [~"a", ~"b"]],
    Plan = [details([Instance]) || Instance <- Instances] ++ [details([])],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_resource_instances:all_detailed(Client, #{per_page => 1}),
        {ok, Read} = permitio_pages:to_list(Iterator),
        ?assertMatch(
            [#{key := ~"a", relationships := []}, #{key := ~"b", relationships := []}], Read
        ),
        Path = ~"/v2/facts/p/e/resource_instances/detailed",
        ?assertEqual(
            [
                {~"GET", <<Path/binary, "?page=1&per_page=1">>, none},
                {~"GET", <<Path/binary, "?page=2&per_page=1">>, none},
                {~"GET", <<Path/binary, "?page=3&per_page=1">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% One instance

get_hides_the_attributes_test() ->
    Reply = (instance(~"a b"))#{attributes => #{owner => ~"Ann", size => 9007199254740993}},
    permitio_fixture:run([{reply, 200, Reply}], fun(Client, Stub) ->
        {ok, #{attributes := Attributes} = Instance} =
            permitio_resource_instances:get(Client, ~"document:a b"),
        ?assertEqual(#{~"owner" => ~"Ann", ~"size" => 9007199254740993}, Attributes()),
        ?assertEqual(nomatch, re:run(io_lib:format("~tp", [Instance]), "Ann|9007199254740993")),
        ?assertEqual(
            [{~"GET", ~"/v2/facts/p/e/resource_instances/document%3Aa%20b", none}],
            permitio_fixture:sent(Stub)
        )
    end).

create_takes_the_hidden_attributes_of_another_instance_test() ->
    Reply = {reply, 200, (instance(~"doc-1"))#{attributes => #{size => 3}}},
    permitio_fixture:run([Reply, Reply], fun(Client, Stub) ->
        {ok, Instance} = permitio_resource_instances:get(Client, ~"document:doc-1"),
        Copy = maps:with([resource, tenant, attributes], Instance),
        {ok, Created} = permitio_resource_instances:create(Client, Copy#{key => ~"doc-2"}),
        ?assertMatch(#{key := ~"doc-1", resource := ~"document", tenant := ~"acme"}, Created),
        ?assertEqual(
            {~"POST", ~"/v2/facts/p/e/resource_instances", #{
                ~"key" => ~"doc-2",
                ~"resource" => ~"document",
                ~"tenant" => ~"acme",
                ~"attributes" => #{~"size" => 3}
            }},
            lists:last(permitio_fixture:sent(Stub))
        )
    end).

update_sets_or_clears_the_attributes_test() ->
    Reply = {reply, 200, instance(~"a b")},
    permitio_fixture:run([Reply, Reply], fun(Client, Stub) ->
        {ok, Updated} = permitio_resource_instances:update(Client, ~"document:a b", #{
            attributes => #{size => 3}
        }),
        ?assertMatch(#{key := ~"a b"}, Updated),
        {ok, _} = permitio_resource_instances:update(Client, ~"1", #{attributes => null}),
        ?assertEqual(
            [
                {~"PATCH", ~"/v2/facts/p/e/resource_instances/document%3Aa%20b", #{
                    ~"attributes" => #{~"size" => 3}
                }},
                {~"PATCH", ~"/v2/facts/p/e/resource_instances/1", #{~"attributes" => null}}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% `GET .../detailed` is another list, for the API and for the PDP.
get_refuses_detailed_without_its_resource_test_() ->
    [
        {Title, fun() ->
            permitio_fixture:run(Options, [], fun(Client, Stub) ->
                {error, Error} = permitio_resource_instances:get(Client, Instance),
                ?assertMatch(#{kind := invalid_argument}, Error),
                ?assertEqual(
                    <<"get_resource_instance: instance_id is detailed, which is no instance. ",
                        "Name it with its resource, such as document:detailed, or use its ID">>,
                    map_get(message, Error)
                ),
                ?assertEqual([], permitio_fixture:sent(Stub))
            end)
        end}
     || {Title, Options, Instance} <- [
            {"the API", #{}, ~"detailed"},
            {"the PDP", #{facts_via_pdp => true, scope => unset}, ~"detailed"},
            {"a hidden value", #{}, fun() -> ~"detailed" end}
        ]
    ].

get_takes_detailed_with_its_resource_test() ->
    permitio_fixture:run([{reply, 200, instance(~"detailed")}], fun(Client, Stub) ->
        {ok, _} = permitio_resource_instances:get(Client, ~"document:detailed"),
        ?assertEqual(
            [{~"GET", ~"/v2/facts/p/e/resource_instances/document%3Adetailed", none}],
            permitio_fixture:sent(Stub)
        )
    end).

delete_test() ->
    permitio_fixture:run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_resource_instances:delete(Client, ~"document:a b")),
        ?assertEqual(
            [{~"DELETE", ~"/v2/facts/p/e/resource_instances/document%3Aa%20b", none}],
            permitio_fixture:sent(Stub)
        )
    end).

%% Several instances

bulk_calls_test() ->
    Reply = {reply, 200, #{}},
    permitio_fixture:run([Reply, Reply], fun(Client, Stub) ->
        Instances = [
            (new(~"doc-1"))#{attributes => #{size => 3}},
            #{key => ~"f1", resource => ~"folder", tenant => ~"acme"}
        ],
        ?assertEqual(ok, permitio_resource_instances:bulk_replace(Client, Instances)),
        Keys = [~"document:doc-1", ~"folder:f1"],
        ?assertEqual(ok, permitio_resource_instances:bulk_delete(Client, Keys)),
        ?assertEqual(
            [
                {~"PUT", ~"/v2/facts/p/e/bulk/resource_instances", #{
                    ~"operations" => [
                        #{
                            ~"key" => ~"doc-1",
                            ~"resource" => ~"document",
                            ~"tenant" => ~"acme",
                            ~"attributes" => #{~"size" => 3}
                        },
                        #{~"key" => ~"f1", ~"resource" => ~"folder", ~"tenant" => ~"acme"}
                    ]
                }},
                {~"DELETE", ~"/v2/facts/p/e/bulk/resource_instances", #{~"idents" => Keys}}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% What waits

changes_of_one_instance_can_wait_for_the_pdp_test() ->
    Options = #{facts_via_pdp => true, scope => unset},
    Reply = {reply, 200, instance(~"doc-1")},
    permitio_fixture:run(Options, [Reply, Reply], fun(Client, Stub) ->
        View = permitio:wait_for_sync(Client, {1500, fail}),
        {ok, _} = permitio_resource_instances:create(View, new(~"doc-1")),
        {ok, _} = permitio_resource_instances:update(View, ~"document:doc-1", #{}),
        ?assertMatch(
            [
                {~"POST", ~"/facts/resource_instances", _},
                {~"PATCH", ~"/facts/resource_instances/document%3Adoc-1", _}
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
            {list(#{tenants => ~"acme"}), "list_resource_instances: the options have no tenants"},
            {
                list(#{~"tenant" => ~"acme"}),
                "list_resource_instances: the options need the atom tenant as a key, not a text"
            },
            {
                list(#{tenant => undefined}),
                "list_resource_instances: tenant is not set. Leave it out"
            },
            {
                list(#{resource => ~" "}),
                "list_resource_instances: resource is blank. Give a value, or leave it out"
            },
            {
                list(#{search => []}),
                "list_resource_instances: search is empty. Leave it out, or name at least one"
            },
            {list(#{search => [~"a", null]}), "list_resource_instances: search " ++ Text},
            {
                list_detailed(#{search => null}),
                "list_resource_instances_detailed: search is not set. Leave it out"
            },
            {
                fun(Client) -> permitio_resource_instances:get(Client, "document:doc-1") end,
                "get_resource_instance: instance_id " ++ Text
            },
            {
                fun(Client) -> permitio_resource_instances:delete(Client, ~"document:a/b") end,
                "delete_resource_instance: instance_id has a slash or a control character"
            },
            {
                create(maps:remove(tenant, new(~"doc-1"))),
                "create_resource_instance: instance needs the field tenant"
            },
            {
                create((new(~"doc-1"))#{attribute => #{}}),
                "create_resource_instance: instance has no field attribute"
            },
            {
                create((new(~"doc-1"))#{attributes => null}),
                "create_resource_instance: instance.attributes cannot be null here. Leave the "
                "field out"
            },
            {
                create((new(~"doc-1"))#{attributes => #{size => 1 bsl 64}}),
                "create_resource_instance: instance.attributes has a number that does not fit "
                "into 64 bits. Send it as text"
            },
            {
                fun(Client) ->
                    permitio_resource_instances:update(Client, ~"1", #{tenant => ~"acme"})
                end,
                "update_resource_instance: update has no field tenant"
            },
            {
                fun(Client) ->
                    permitio_resource_instances:bulk_replace(Client, [new(~"doc-1"), #{}])
                end,
                "bulk_replace_resource_instances: instances[1] needs the field key"
            },
            {
                fun(Client) ->
                    permitio_resource_instances:bulk_delete(Client, ~"document:doc-1")
                end,
                "bulk_delete_resource_instances: instances must be a list"
            }
        ]
    ].

list(Options) ->
    fun(Client) -> permitio_resource_instances:list(Client, Options) end.

list_detailed(Options) ->
    fun(Client) -> permitio_resource_instances:list_detailed(Client, Options) end.

create(Instance) ->
    fun(Client) -> permitio_resource_instances:create(Client, Instance) end.

%% Requests and replies

new(Key) ->
    #{key => Key, resource => ~"document", tenant => ~"acme"}.

details(Instances) ->
    {reply, 200, #{data => Instances}}.

instance(Key) ->
    #{
        key => Key,
        resource => ~"document",
        resource_id => ~"2",
        tenant => ~"acme",
        tenant_id => ~"3",
        attributes => #{},
        id => ~"1",
        organization_id => ~"o",
        project_id => ~"p",
        environment_id => ~"e",
        created_at => ~"2026-01-02T03:04:05",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.
