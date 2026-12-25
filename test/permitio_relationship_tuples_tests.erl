-module(permitio_relationship_tuples_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

-define(PATH, "/v2/facts/p/e/relationship_tuples").

%% Lists

list_sends_the_filters_and_the_page_test() ->
    Plan = [{reply, 200, [tuple(~"document:doc-1")]}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, Page} = permitio_relationship_tuples:list(Client, #{
            subject => ~"folder:f1",
            subject_type => ~"folder",
            relation => ~"parent",
            object => ~"document:doc-1",
            object_type => ~"document",
            tenant => ~"a b",
            page => 2,
            per_page => 5
        }),
        ?assertMatch(
            #{
                items := [#{subject := ~"folder:f1", object_key := ~"document:doc-1"}],
                total_count := null
            },
            Page
        ),
        ?assertEqual(
            [
                {
                    ~"GET",
                    <<?PATH, "?subject=folder%3Af1&subject_type=folder&relation=parent",
                        "&object=document%3Adoc-1&object_type=document&tenant=a%20b",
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
        ?assertMatch({ok, #{items := []}}, permitio_relationship_tuples:list(Client)),
        ?assertEqual({ok, []}, permitio_pages:to_list(permitio_relationship_tuples:all(Client))),
        ?assertMatch({ok, #{items := []}}, permitio_relationship_tuples:list_detailed(Client)),
        ?assertEqual(
            {ok, []}, permitio_pages:to_list(permitio_relationship_tuples:all_detailed(Client))
        ),
        ?assertEqual(
            [
                {~"GET", <<?PATH, "?page=1">>, none},
                {~"GET", <<?PATH, "?page=1&per_page=100">>, none},
                {~"GET", <<?PATH, "/detailed?page=1">>, none},
                {~"GET", <<?PATH, "/detailed?page=1&per_page=100">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_reads_page_after_page_test() ->
    Plan = [
        {reply, 200, [tuple(~"document:doc-1")]},
        {reply, 200, [tuple(~"document:doc-2")]},
        {reply, 200, []}
    ],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_relationship_tuples:all(Client, #{relation => ~"parent"}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Tuples} = permitio_pages:to_list(Iterator),
        ?assertMatch(
            [#{object_key := ~"document:doc-1"}, #{object_key := ~"document:doc-2"}], Tuples
        ),
        ?assertEqual(
            [
                {~"GET", <<?PATH, "?relation=parent&page=1&per_page=100">>, none},
                {~"GET", <<?PATH, "?relation=parent&page=2&per_page=100">>, none},
                {~"GET", <<?PATH, "?relation=parent&page=3&per_page=100">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

list_detailed_hides_the_attributes_test() ->
    Plan = [{reply, 200, #{data => [detailed(~"document:doc-1")], total_count => 1}}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        {ok, #{items := [Tuple], total_count := 1} = Page} =
            permitio_relationship_tuples:list_detailed(Client, #{tenant => ~"acme"}),
        ?assertMatch(
            #{
                subject := ~"folder:f1",
                relation_details := #{key := ~"parent", name := ~"Parent"},
                object_details := null,
                tenant_details := #{key := ~"acme", name := ~"Acme"}
            },
            Tuple
        ),
        #{subject_details := #{key := ~"f1", attributes := Attributes}} = Tuple,
        ?assertEqual(#{~"size" => 9007199254740993}, Attributes()),
        ?assertEqual(nomatch, re:run(io_lib:format("~tp", [Page]), "9007199254740993")),
        ?assertEqual(
            [{~"GET", <<?PATH, "/detailed?tenant=acme&page=1">>, none}],
            permitio_fixture:sent(Stub)
        )
    end).

all_detailed_reads_page_after_page_test() ->
    Plan = [
        {reply, 200, #{data => [detailed(~"document:doc-1")]}},
        {reply, 200, #{data => [detailed(~"document:doc-2")]}},
        {reply, 200, #{data => []}}
    ],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        Iterator = permitio_relationship_tuples:all_detailed(Client, #{object_type => ~"document"}),
        {ok, Tuples} = permitio_pages:to_list(Iterator),
        ?assertMatch(
            [#{object_key := ~"document:doc-1"}, #{object_key := ~"document:doc-2"}], Tuples
        ),
        Path = ~"/v2/facts/p/e/relationship_tuples/detailed?object_type=document",
        ?assertEqual(
            [
                {~"GET", <<Path/binary, "&page=1&per_page=100">>, none},
                {~"GET", <<Path/binary, "&page=2&per_page=100">>, none},
                {~"GET", <<Path/binary, "&page=3&per_page=100">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% One tuple

create_sends_the_object_key_as_the_object_test() ->
    permitio_fixture:run([{reply, 200, tuple(~"document:doc-1")}], fun(Client, Stub) ->
        {ok, Tuple} = permitio_relationship_tuples:create(Client, (given())#{tenant => ~"acme"}),
        ?assertMatch(#{object_key := ~"document:doc-1", object_id := ~"4"}, Tuple),
        ?assertEqual(
            [{~"POST", <<?PATH>>, (sent())#{~"tenant" => ~"acme"}}], permitio_fixture:sent(Stub)
        )
    end).

delete_test() ->
    permitio_fixture:run([{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_relationship_tuples:delete(Client, given())),
        ?assertEqual([{~"DELETE", <<?PATH>>, sent()}], permitio_fixture:sent(Stub))
    end).

%% Several tuples

bulk_calls_test() ->
    permitio_fixture:run([{reply, 200, #{}}, {reply, 200, #{}}], fun(Client, Stub) ->
        Tuples = [given(), (given())#{subject := ~"folder:f2"}],
        ?assertEqual(ok, permitio_relationship_tuples:bulk_create(Client, Tuples)),
        ?assertEqual(ok, permitio_relationship_tuples:bulk_delete(Client, Tuples)),
        Sent = [sent(), (sent())#{~"subject" := ~"folder:f2"}],
        ?assertEqual(
            [
                {~"POST", <<?PATH, "/bulk">>, #{~"operations" => Sent}},
                {~"DELETE", <<?PATH, "/bulk">>, #{~"idents" => Sent}}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% What is sent again, and what waits

%% The API returns or skips a tuple that is there, so a second request changes nothing.
creates_again_after_an_unclear_failure_test() ->
    Options = #{max_retries => 1, max_backoff => 0},
    Failure = {reply, 503, #{}},
    Plan = [Failure, {reply, 200, tuple(~"document:doc-1")}, Failure, {reply, 200, #{}}],
    permitio_fixture:run(Options, Plan, fun(Client, _) ->
        ?assertMatch({ok, _}, permitio_relationship_tuples:create(Client, given())),
        ?assertEqual(ok, permitio_relationship_tuples:bulk_create(Client, [given()]))
    end).

only_create_can_wait_for_the_pdp_test() ->
    Options = #{facts_via_pdp => true, scope => unset},
    Plan = [{reply, 200, tuple(~"document:doc-1")}],
    permitio_fixture:run(Options, Plan, fun(Client, Stub) ->
        View = permitio:wait_for_sync(Client, {1500, fail}),
        {ok, _} = permitio_relationship_tuples:create(View, given()),
        [
            ?assertMatch({error, #{kind := invalid_argument}}, Result)
         || Result <- [
                permitio_relationship_tuples:list(View),
                permitio_relationship_tuples:list_detailed(View),
                permitio_relationship_tuples:delete(View, given()),
                permitio_relationship_tuples:bulk_create(View, [given()]),
                permitio_relationship_tuples:bulk_delete(View, [given()])
            ]
        ],
        ?assertEqual(
            [{~"POST", ~"/facts/relationship_tuples", sent()}], permitio_fixture:sent(Stub)
        ),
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
            %% The filter has the name of the API, and the field of a tuple another one.
            {
                list(#{object_key => ~"document:doc-1"}),
                "list_relationship_tuples: the options have no object_key"
            },
            {
                list(#{object => undefined}),
                "list_relationship_tuples: object is not set. Leave it out"
            },
            {
                list(#{subject => [~"folder:f1", ~"folder:f2"]}),
                "list_relationship_tuples: subject " ++ Text
            },
            {
                fun(Client) ->
                    permitio_relationship_tuples:list_detailed(Client, #{tenant => ~" "})
                end,
                "list_relationship_tuples_detailed: tenant is blank. Give a value, or leave it out"
            },
            {
                fun(Client) ->
                    Options = #{page => 0},
                    permitio_pages:next(permitio_relationship_tuples:all_detailed(Client, Options))
                end,
                "list_relationship_tuples_detailed: page must be an integer from 1"
            },
            {
                create(maps:remove(object_key, given())),
                "create_relationship_tuple: tuple needs the field object_key"
            },
            {
                create((given())#{object => ~"document:doc-1"}),
                "create_relationship_tuple: tuple has no field object"
            },
            {
                fun(Client) ->
                    permitio_relationship_tuples:delete(Client, (given())#{tenant => ~"acme"})
                end,
                "delete_relationship_tuple: tuple has no field tenant"
            },
            {
                fun(Client) ->
                    permitio_relationship_tuples:bulk_create(Client, [
                        given(), (given())#{relation := parent}
                    ])
                end,
                "bulk_create_relationship_tuples: tuples[1].relation " ++ Text
            },
            {
                fun(Client) -> permitio_relationship_tuples:bulk_delete(Client, given()) end,
                "bulk_delete_relationship_tuples: tuples must be a list"
            }
        ]
    ].

list(Options) ->
    fun(Client) -> permitio_relationship_tuples:list(Client, Options) end.

create(Tuple) ->
    fun(Client) -> permitio_relationship_tuples:create(Client, Tuple) end.

%% One tuple, as a caller writes it and as it arrives

given() ->
    #{subject => ~"folder:f1", relation => ~"parent", object_key => ~"document:doc-1"}.

sent() ->
    #{~"subject" => ~"folder:f1", ~"relation" => ~"parent", ~"object" => ~"document:doc-1"}.

%% Replies

tuple(Object) ->
    #{
        id => ~"1",
        subject => ~"folder:f1",
        subject_id => ~"2",
        relation => ~"parent",
        relation_id => ~"3",
        object => Object,
        object_id => ~"4",
        tenant => ~"acme",
        tenant_id => ~"5",
        organization_id => ~"o",
        project_id => ~"p",
        environment_id => ~"e",
        created_at => ~"2026-01-02T03:04:05",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.

detailed(Object) ->
    (tuple(Object))#{
        subject_details => #{
            key => ~"f1",
            resource => ~"folder",
            tenant => ~"acme",
            attributes => #{size => 9007199254740993}
        },
        relation_details => #{key => ~"parent", name => ~"Parent"},
        tenant_details => #{key => ~"acme", name => ~"Acme"}
    }.
