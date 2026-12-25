-module(permitio_condition_sets_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

list_sends_the_filters_and_the_page_test() ->
    Plan = [{reply, 200, #{data => [set(~"adults")], total_count => 7, page_count => 4}}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, Page} = permitio_condition_sets:list(Client, #{
            search => ~"a&b",
            type => ~"userset",
            include_total_count => true,
            page => 2,
            per_page => 5
        }),
        ?assertMatch(#{items := [#{key := ~"adults"}], total_count := 7, page_count := 4}, Page),
        ?assertEqual(
            [
                {
                    ~"GET",
                    <<"/v2/schema/p/e/condition_sets?search=a%26b&type=userset",
                        "&include_total_count=true&page=2&per_page=5">>,
                    none
                }
            ],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    permitio_fixture:run([sets([]), sets([])], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_condition_sets:list(Client)),
        ?assertEqual({ok, []}, permitio_pages:to_list(permitio_condition_sets:all(Client))),
        ?assertEqual(
            [
                {~"GET", ~"/v2/schema/p/e/condition_sets?page=1", none},
                {~"GET", ~"/v2/schema/p/e/condition_sets?page=1&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

an_empty_filter_is_sent_test() ->
    permitio_fixture:run([sets([])], fun(Client, Stub) ->
        Filters = #{search => ~"", type => ~""},
        ?assertMatch({ok, _}, permitio_condition_sets:list(Client, Filters)),
        Target = ~"/v2/schema/p/e/condition_sets?search=&type=&page=1",
        ?assertEqual([{~"GET", Target, none}], permitio_fixture:sent(Stub))
    end).

all_reads_page_after_page_test() ->
    Plan = [sets([set(~"a")]), sets([set(~"b")]), sets([])],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_condition_sets:all(Client, #{type => ~"resourceset"}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Sets} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{key := ~"a"}, #{key := ~"b"}], Sets),
        Path = ~"/v2/schema/p/e/condition_sets?type=resourceset",
        ?assertEqual(
            [
                {~"GET", <<Path/binary, "&page=1&per_page=100">>, none},
                {~"GET", <<Path/binary, "&page=2&per_page=100">>, none},
                {~"GET", <<Path/binary, "&page=3&per_page=100">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

get_names_a_problem_with_the_conditions_test() ->
    Issue = #{code => ~"too_large", message => ~"Too many", since => ~"2026-01-02T03:04:05"},
    Reply = (set(~"a|b"))#{render_issue => Issue},
    permitio_fixture:run([{reply, 200, Reply}], fun(Client, Stub) ->
        {ok, Set} = permitio_condition_sets:get(Client, ~"a|b"),
        ?assertMatch(
            #{
                type := ~"userset",
                parent_id := null,
                render_issue := #{code := ~"too_large", since := ~"2026-01-02T03:04:05Z"}
            },
            Set
        ),
        ?assertEqual(
            [{~"GET", ~"/v2/schema/p/e/condition_sets/a%7Cb", none}], permitio_fixture:sent(Stub)
        )
    end).

create_keeps_large_numbers_in_the_conditions_test() ->
    Conditions = #{~"allOf" => [#{~"user.age" => #{~"greater-than" => 9007199254740993}}]},
    Reply = (set(~"adults"))#{conditions => Conditions},
    permitio_fixture:run([{reply, 200, Reply}], fun(Client, Stub) ->
        {ok, Set} = permitio_condition_sets:create(Client, #{
            key => ~"adults",
            name => ~"Adults",
            %% The names in the conditions can be atoms too.
            conditions => #{allOf => [#{~"user.age" => #{'greater-than' => 9007199254740993}}]}
        }),
        ?assertMatch(#{key := ~"adults", conditions := Conditions}, Set),
        ?assertEqual(
            [
                {~"POST", ~"/v2/schema/p/e/condition_sets", #{
                    ~"key" => ~"adults", ~"name" => ~"Adults", ~"conditions" => Conditions
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

create_sends_the_resource_of_a_resource_set_test() ->
    permitio_fixture:run([{reply, 200, (set(~"drafts"))#{type => ~"resourceset"}}], fun(
        Client, Stub
    ) ->
        {ok, _} = permitio_condition_sets:create(Client, #{
            key => ~"drafts", name => ~"Drafts", type => ~"resourceset", resource_id => ~"document"
        }),
        ?assertEqual(
            [
                {~"POST", ~"/v2/schema/p/e/condition_sets", #{
                    ~"key" => ~"drafts",
                    ~"name" => ~"Drafts",
                    ~"type" => ~"resourceset",
                    ~"resource_id" => ~"document"
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

update_clears_the_parent_test() ->
    permitio_fixture:run([{reply, 200, set(~"a|b")}], fun(Client, Stub) ->
        {ok, Set} = permitio_condition_sets:update(Client, ~"a|b", #{
            name => ~"Adults", parent_id => null
        }),
        ?assertMatch(#{key := ~"a|b", parent_id := null}, Set),
        ?assertEqual(
            [
                {~"PATCH", ~"/v2/schema/p/e/condition_sets/a%7Cb", #{
                    ~"name" => ~"Adults", ~"parent_id" => null
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

delete_test() ->
    permitio_fixture:run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_condition_sets:delete(Client, ~"a|b")),
        ?assertEqual(
            [{~"DELETE", ~"/v2/schema/p/e/condition_sets/a%7Cb", none}],
            permitio_fixture:sent(Stub)
        )
    end).

one_reply_has_the_whole_family_test() ->
    Plan = [{reply, 200, [set(~"b"), set(~"a")]}, {reply, 200, [set(~"d")]}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, Ancestors} = permitio_condition_sets:ancestors(Client, ~"a|b"),
        ?assertMatch([#{key := ~"b"}, #{key := ~"a"}], Ancestors),
        {ok, Descendants} = permitio_condition_sets:descendants(Client, ~"a|b"),
        ?assertMatch([#{key := ~"d"}], Descendants),
        ?assertEqual(
            [
                {~"GET", ~"/v2/schema/p/e/condition_sets/a%7Cb/ancestors", none},
                {~"GET", ~"/v2/schema/p/e/condition_sets/a%7Cb/descendants", none}
            ],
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
            {list(#{kind => ~"userset"}), "list_condition_sets: the options have no kind"},
            %% An atom is easy to write here.
            {list(#{type => userset}), "list_condition_sets: type " ++ Text},
            {list(#{search => null}), "list_condition_sets: search is not set. Leave it out"},
            {
                list(#{include_total_count => 1}),
                "list_condition_sets: include_total_count must be true or false"
            },
            {
                fun(Client) ->
                    Options = #{include_total_count => true},
                    permitio_pages:next(permitio_condition_sets:all(Client, Options))
                end,
                "list_condition_sets: the options have no include_total_count"
            },
            {
                fun(Client) -> permitio_condition_sets:get(Client, "adults") end,
                "get_condition_set: condition_set_id " ++ Text
            },
            {
                fun(Client) -> permitio_condition_sets:create(Client, #{key => ~"adults"}) end,
                "create_condition_set: condition_set needs the field name"
            },
            {
                create(#{condition => #{}}),
                "create_condition_set: condition_set has no field condition"
            },
            {
                create(#{type => userset}), "create_condition_set: condition_set.type " ++ Text
            },
            %% Without a type, the API makes a user set.
            {
                create(#{resource_id => ~"document"}),
                "create_condition_set: condition_set.resource_id is for a resource set, and this "
                "is a user set. Set the type to resourceset, or leave the resource_id out"
            },
            {
                create(#{type => ~"userset", resource_id => ~"document"}),
                "create_condition_set: condition_set.resource_id is for a resource set, and this "
                "is a user set. Set the type to resourceset, or leave the resource_id out"
            },
            {
                create(#{conditions => #{~"user.age" => {18, 21}}}),
                "create_condition_set: condition_set.conditions has a value that JSON does not "
                "have. Use text as a binary, a number, a boolean, null, a list or a map"
            },
            {
                update(#{conditions => null}),
                "update_condition_set: update.conditions cannot be null here. Leave the field out"
            },
            %% An update cannot change these.
            {update(#{key => ~"b"}), "update_condition_set: update has no field key"},
            {update(#{type => ~"userset"}), "update_condition_set: update has no field type"},
            {
                fun(Client) -> permitio_condition_sets:delete(Client, ~"a/b") end,
                "delete_condition_set: condition_set_id has a slash or a control character"
            },
            {
                fun(Client) -> permitio_condition_sets:ancestors(Client, ~" ") end,
                "get_condition_set_ancestors: condition_set_id is blank"
            },
            {
                fun(Client) -> permitio_condition_sets:descendants(Client, ~"..") end,
                "get_condition_set_descendants: condition_set_id has a part that is . or .."
            }
        ]
    ].

list(Options) ->
    fun(Client) -> permitio_condition_sets:list(Client, Options) end.

create(More) ->
    fun(Client) ->
        permitio_condition_sets:create(Client, More#{key => ~"adults", name => ~"Adults"})
    end.

update(Update) ->
    fun(Client) -> permitio_condition_sets:update(Client, ~"a", Update) end.

%% Replies

sets(Sets) ->
    {reply, 200, #{data => Sets}}.

set(Key) ->
    #{
        key => Key,
        name => ~"Adults",
        type => ~"userset",
        id => ~"1",
        organization_id => ~"o",
        project_id => ~"p",
        environment_id => ~"e",
        created_at => ~"2026-01-02T03:04:05",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.
