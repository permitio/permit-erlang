-module(permitio_resource_relations_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

list_sends_the_page_test() ->
    Plan = [{reply, 200, #{data => [relation(~"parent")], total_count => 7, page_count => 2}}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, Page} = permitio_resource_relations:list(Client, ~"a|b", #{page => 2, per_page => 5}),
        ?assertMatch(#{items := [#{key := ~"parent"}], total_count := 7, page_count := 2}, Page),
        ?assertEqual(
            [{~"GET", ~"/v2/schema/p/e/resources/a%7Cb/relations?page=2&per_page=5", none}],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    permitio_fixture:run([relations([]), relations([])], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_resource_relations:list(Client, ~"a|b")),
        ?assertEqual(
            {ok, []}, permitio_pages:to_list(permitio_resource_relations:all(Client, ~"a|b"))
        ),
        ?assertEqual(
            [
                {~"GET", ~"/v2/schema/p/e/resources/a%7Cb/relations?page=1", none},
                {~"GET", ~"/v2/schema/p/e/resources/a%7Cb/relations?page=1&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Plan = [relations([relation(~"a")]), relations([relation(~"b")]), relations([])],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_resource_relations:all(Client, ~"a|b", #{per_page => 1}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Relations} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{key := ~"a"}, #{key := ~"b"}], Relations),
        ?assertEqual(
            [
                {~"GET", ~"/v2/schema/p/e/resources/a%7Cb/relations?page=1&per_page=1", none},
                {~"GET", ~"/v2/schema/p/e/resources/a%7Cb/relations?page=2&per_page=1", none},
                {~"GET", ~"/v2/schema/p/e/resources/a%7Cb/relations?page=3&per_page=1", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

get_test() ->
    permitio_fixture:run([{reply, 200, relation(~"c d")}], fun(Client, Stub) ->
        ?assertMatch(
            {ok, #{key := ~"c d", object_resource := ~"document", description := null}},
            permitio_resource_relations:get(Client, ~"a|b", ~"c d")
        ),
        ?assertEqual(
            [{~"GET", ~"/v2/schema/p/e/resources/a%7Cb/relations/c%20d", none}],
            permitio_fixture:sent(Stub)
        )
    end).

create_test() ->
    permitio_fixture:run([{reply, 200, relation(~"parent")}], fun(Client, Stub) ->
        {ok, Relation} = permitio_resource_relations:create(Client, ~"a|b", #{
            key => ~"parent", name => ~"Parent", subject_resource => ~"folder"
        }),
        ?assertMatch(#{key := ~"parent", subject_resource := ~"folder"}, Relation),
        ?assertEqual(
            [
                {~"POST", ~"/v2/schema/p/e/resources/a%7Cb/relations", #{
                    ~"key" => ~"parent", ~"name" => ~"Parent", ~"subject_resource" => ~"folder"
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

delete_test() ->
    permitio_fixture:run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_resource_relations:delete(Client, ~"a|b", ~"c d")),
        ?assertEqual(
            [{~"DELETE", ~"/v2/schema/p/e/resources/a%7Cb/relations/c%20d", none}],
            permitio_fixture:sent(Stub)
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
            {
                fun(Client) ->
                    permitio_resource_relations:list(Client, ~"document", #{search => ~"a"})
                end,
                "list_resource_relations: the options have no search"
            },
            {
                fun(Client) ->
                    permitio_pages:next(permitio_resource_relations:all(Client, document))
                end,
                "list_resource_relations: resource_id " ++ Text
            },
            {
                fun(Client) -> permitio_resource_relations:get(Client, ~"document", parent) end,
                "get_resource_relation: relation_id " ++ Text
            },
            {
                fun(Client) ->
                    permitio_resource_relations:create(Client, ~"document", #{
                        key => ~"parent", name => ~"Parent"
                    })
                end,
                "create_resource_relation: relation needs the field subject_resource"
            },
            {
                fun(Client) ->
                    permitio_resource_relations:create(Client, ~"document", #{
                        key => ~"parent", name => ~"Parent", subject => ~"folder"
                    })
                end,
                "create_resource_relation: relation has no field subject"
            },
            {
                fun(Client) -> permitio_resource_relations:delete(Client, ~"document", null) end,
                "delete_resource_relation: relation_id " ++ Text
            }
        ]
    ].

%% Replies

relations(Relations) ->
    {reply, 200, #{data => Relations, total_count => length(Relations)}}.

relation(Key) ->
    #{
        key => Key,
        name => ~"Parent",
        subject_resource => ~"folder",
        subject_resource_id => ~"2",
        object_resource => ~"document",
        object_resource_id => ~"3",
        id => ~"1",
        organization_id => ~"o",
        project_id => ~"p",
        environment_id => ~"e",
        created_at => ~"2026-01-02T03:04:05",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.
