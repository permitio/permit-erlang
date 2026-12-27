-module(permitio_resources_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

list_sends_the_filters_and_the_page_test() ->
    Plan = [{reply, 200, #{data => [resource(~"a|b")], total_count => 7, page_count => 2}}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, Page} = permitio_resources:list(Client, #{
            search => ~"a b",
            attributes => #{owner => ~"billing", ~"level" => 3},
            include_built_in => true,
            include_total_count => true,
            page => 2,
            per_page => 5
        }),
        ?assertMatch(#{items := [#{key := ~"a|b"}], total_count := 7, page_count := 2}, Page),
        ?assertEqual(
            [
                {
                    ~"GET",
                    <<"/v2/schema/p/e/resources?search=a%20b&attr_level=3&attr_owner=billing",
                        "&include_built_in=true&include_total_count=true&page=2&per_page=5">>,
                    none
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    permitio_fixture:run([{reply, 200, []}, {reply, 200, []}], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := [], total_count := null}}, permitio_resources:list(Client)),
        ?assertEqual({ok, []}, permitio_pages:to_list(permitio_resources:all(Client))),
        ?assertEqual(
            [
                {~"GET", ~"/v2/schema/p/e/resources?page=1", none},
                {~"GET", ~"/v2/schema/p/e/resources?page=1&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Plan = [{reply, 200, [resource(~"a")]}, {reply, 200, [resource(~"b")]}, {reply, 200, []}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_resources:all(Client, #{include_built_in => true}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Resources} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{key := ~"a"}, #{key := ~"b"}], Resources),
        Path = ~"/v2/schema/p/e/resources?include_built_in=true",
        ?assertEqual(
            [
                {~"GET", <<Path/binary, "&page=1&per_page=100">>, none},
                {~"GET", <<Path/binary, "&page=2&per_page=100">>, none},
                {~"GET", <<Path/binary, "&page=3&per_page=100">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

get_hides_the_attributes_of_an_action_test() ->
    Reply = (resource(~"a|b"))#{
        actions => #{read => #{id => ~"2", key => ~"read", attributes => #{risk => ~"high"}}},
        type_attributes => #{owner => ~"billing"}
    },
    permitio_fixture:run([{reply, 200, Reply}], fun(Client, Stub) ->
        {ok, Resource} = permitio_resources:get(Client, ~"a|b"),
        #{actions := #{~"read" := #{attributes := Attributes}}} = Resource,
        ?assertEqual(#{~"risk" => ~"high"}, Attributes()),
        ?assertEqual(nomatch, re:run(io_lib:format("~tp", [Resource]), "high")),
        %% Those of the resource itself can be read as they are.
        ?assertMatch(#{type_attributes := #{~"owner" := ~"billing"}}, Resource),
        ?assertEqual(
            [{~"GET", ~"/v2/schema/p/e/resources/a%7Cb", none}], permitio_fixture:sent(Stub)
        )
    end).

create_sends_the_whole_definition_test() ->
    permitio_fixture:run([{reply, 200, resource(~"document")}], fun(Client, Stub) ->
        {ok, Resource} = permitio_resources:create(Client, #{
            key => ~"document",
            name => ~"Document",
            type_attributes => #{owner => ~"billing"},
            actions => #{read => #{}, ~"write" => #{name => ~"Write"}},
            attributes => #{private => #{type => ~"bool"}},
            relations => #{parent => ~"folder"},
            roles => #{
                editor => #{
                    name => ~"Editor",
                    permissions => [~"read", ~"write"],
                    granted_to => #{
                        users_with_role => [
                            #{
                                role => ~"editor",
                                on_resource => ~"folder",
                                linked_by_relation => ~"parent"
                            }
                        ]
                    }
                }
            }
        }),
        ?assertMatch(#{key := ~"document", urn := null, action_groups := #{}}, Resource),
        ?assertEqual(
            [
                {~"POST", ~"/v2/schema/p/e/resources", #{
                    ~"key" => ~"document",
                    ~"name" => ~"Document",
                    ~"type_attributes" => #{~"owner" => ~"billing"},
                    ~"actions" => #{~"read" => #{}, ~"write" => #{~"name" => ~"Write"}},
                    ~"attributes" => #{~"private" => #{~"type" => ~"bool"}},
                    ~"relations" => #{~"parent" => ~"folder"},
                    ~"roles" => #{
                        ~"editor" => #{
                            ~"name" => ~"Editor",
                            ~"permissions" => [~"read", ~"write"],
                            ~"granted_to" => #{
                                ~"users_with_role" => [
                                    #{
                                        ~"role" => ~"editor",
                                        ~"on_resource" => ~"folder",
                                        ~"linked_by_relation" => ~"parent"
                                    }
                                ]
                            }
                        }
                    }
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

update_clears_a_field_test() ->
    permitio_fixture:run([{reply, 200, resource(~"a|b")}], fun(Client, Stub) ->
        {ok, Resource} = permitio_resources:update(Client, ~"a|b", #{
            name => ~"Paper", description => null
        }),
        ?assertMatch(#{key := ~"a|b", description := null}, Resource),
        ?assertEqual(
            [
                {~"PATCH", ~"/v2/schema/p/e/resources/a%7Cb", #{
                    ~"name" => ~"Paper", ~"description" => null
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

replace_test() ->
    permitio_fixture:run([{reply, 200, resource(~"a|b")}], fun(Client, Stub) ->
        {ok, Resource} = permitio_resources:replace(Client, ~"a|b", #{
            name => ~"Paper", actions => #{read => #{}}
        }),
        ?assertMatch(#{key := ~"a|b"}, Resource),
        ?assertEqual(
            [
                {~"PUT", ~"/v2/schema/p/e/resources/a%7Cb", #{
                    ~"name" => ~"Paper", ~"actions" => #{~"read" => #{}}
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

delete_test() ->
    permitio_fixture:run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_resources:delete(Client, ~"a|b")),
        ?assertEqual(
            [{~"DELETE", ~"/v2/schema/p/e/resources/a%7Cb", none}], permitio_fixture:sent(Stub)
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
            {list(#{serach => ~"a"}), "list_resources: the options have no serach"},
            {list(#{search => null}), "list_resources: search is not set. Leave it out"},
            {
                list(#{attributes => #{}}),
                "list_resources: attributes must be a map with at least one attribute"
            },
            {
                list(#{include_built_in => ~"true"}),
                "list_resources: include_built_in must be true or false"
            },
            {
                fun(Client) ->
                    permitio_pages:next(
                        permitio_resources:all(Client, #{include_total_count => true})
                    )
                end,
                "list_resources: the options have no include_total_count"
            },
            {
                fun(Client) -> permitio_resources:get(Client, "document") end,
                "get_resource: resource_id " ++ Text
            },
            {
                create(#{key => ~"document", name => ~"Document"}),
                "create_resource: resource needs the field actions"
            },
            {
                create(#{actions => #{read => #{nmae => ~"Read"}}}),
                "create_resource: resource.actions has no field nmae"
            },
            {
                create(#{actions => [~"read"]}),
                "create_resource: resource.actions must be a map"
            },
            {
                create(#{actions => #{}, attributes => #{private => #{}}}),
                "create_resource: resource.attributes needs the field type"
            },
            {
                fun(Client) -> permitio_resources:update(Client, ~"a", #{key => ~"b"}) end,
                "update_resource: update has no field key"
            },
            {
                fun(Client) -> permitio_resources:update(Client, ~"a", #{roles => null}) end,
                "update_resource: update.roles cannot be null here. Leave the field out"
            },
            {
                fun(Client) -> permitio_resources:replace(Client, ~"a", #{name => ~"Paper"}) end,
                "replace_resource: replacement needs the field actions"
            },
            {
                fun(Client) -> permitio_resources:delete(Client, null) end,
                "delete_resource: resource_id " ++ Text
            }
        ]
    ].

list(Options) ->
    fun(Client) -> permitio_resources:list(Client, Options) end.

create(Resource) ->
    fun(Client) -> permitio_resources:create(Client, Resource) end.

%% A reply

resource(Key) ->
    #{
        key => Key,
        name => ~"Document",
        id => ~"1",
        organization_id => ~"o",
        project_id => ~"p",
        environment_id => ~"e",
        created_at => ~"2026-01-02T03:04:05",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.
