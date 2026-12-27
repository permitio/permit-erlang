-module(permitio_policy_guards_tests).
-moduledoc false.
%% What the wire cases of api-specs/conformance cannot show, and one call of each operation.

-include_lib("eunit/include/eunit.hrl").

%% The guards belong to the organization, so no call may look up the project and the environment.
-define(NO_SCOPE, #{scope => unset}).
-define(PROJECT, #{project_id => ~"shop"}).

%% Scopes

list_scopes_sends_the_page_test() ->
    permitio_fixture:run(?NO_SCOPE, [{reply, 200, [scope(~"main")]}], fun(Client, Stub) ->
        {ok, Page} = permitio_policy_guards:list_scopes(Client, #{page => 2, per_page => 5}),
        ?assertMatch(
            #{
                items := [
                    #{key := ~"main", policy_guard_scope_details := [#{project_id := ~"shop"}]}
                ],
                total_count := null
            },
            Page
        ),
        ?assertEqual(
            [{~"GET", ~"/v2/policy_guards/scopes?page=2&per_page=5", none}],
            permitio_fixture:sent(Stub)
        )
    end).

lists_without_options_test() ->
    Empty = {reply, 200, []},
    permitio_fixture:run(?NO_SCOPE, [Empty, Empty, Empty, Empty], fun(Client, Stub) ->
        ?assertMatch({ok, #{items := []}}, permitio_policy_guards:list_scopes(Client)),
        ?assertEqual({ok, []}, permitio_pages:to_list(permitio_policy_guards:all_scopes(Client))),
        ?assertMatch({ok, #{items := []}}, permitio_policy_guards:list_rules(Client, ~"a|b")),
        Rules = permitio_policy_guards:all_rules(Client, ~"a|b"),
        ?assertEqual({ok, []}, permitio_pages:to_list(Rules)),
        ?assertEqual(
            [
                {~"GET", ~"/v2/policy_guards/scopes?page=1", none},
                {~"GET", ~"/v2/policy_guards/scopes?page=1&per_page=100", none},
                {~"GET", ~"/v2/policy_guards/scopes/a%7Cb/rules?page=1", none},
                {~"GET", ~"/v2/policy_guards/scopes/a%7Cb/rules?page=1&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

all_scopes_reads_page_after_page_test() ->
    Plan = [{reply, 200, [scope(~"a")]}, {reply, 200, [scope(~"b")]}, {reply, 200, []}],
    permitio_fixture:run(?NO_SCOPE, Plan, fun(Client, Stub) ->
        Iterator = permitio_policy_guards:all_scopes(Client, #{per_page => 1}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Scopes} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{key := ~"a"}, #{key := ~"b"}], Scopes),
        ?assertEqual(
            [
                {~"GET", ~"/v2/policy_guards/scopes?page=1&per_page=1", none},
                {~"GET", ~"/v2/policy_guards/scopes?page=2&per_page=1", none},
                {~"GET", ~"/v2/policy_guards/scopes?page=3&per_page=1", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

get_scope_test() ->
    permitio_fixture:run(?NO_SCOPE, [{reply, 200, scope(~"a|b")}], fun(Client, Stub) ->
        {ok, Scope} = permitio_policy_guards:get_scope(Client, ~"a|b"),
        ?assertMatch(#{policy_guard_scope_details := [#{project_id := ~"shop"}]}, Scope),
        ?assertEqual(
            [{~"GET", ~"/v2/policy_guards/scopes/a%7Cb", none}], permitio_fixture:sent(Stub)
        )
    end).

create_scope_test() ->
    permitio_fixture:run(?NO_SCOPE, [{reply, 200, scope(~"main")}], fun(Client, Stub) ->
        {ok, Scope} = permitio_policy_guards:create_scope(Client, #{
            key => ~"main", policy_guard_scope_details => [?PROJECT]
        }),
        ?assertMatch(#{key := ~"main"}, Scope),
        ?assertEqual(
            [
                {~"POST", ~"/v2/policy_guards/scopes", #{
                    ~"key" => ~"main",
                    ~"policy_guard_scope_details" => [#{~"project_id" => ~"shop"}]
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

delete_scope_test() ->
    permitio_fixture:run(?NO_SCOPE, [{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_policy_guards:delete_scope(Client, ~"a|b")),
        ?assertEqual(
            [{~"DELETE", ~"/v2/policy_guards/scopes/a%7Cb", none}], permitio_fixture:sent(Stub)
        )
    end).

%% Projects

associate_project_test() ->
    Plan = [task(~"success", scope(~"main")), task(~"processing", null)],
    permitio_fixture:run(?NO_SCOPE, Plan, fun(Client, Stub) ->
        {ok, Done} =
            permitio_policy_guards:associate_project(Client, ~"a|b", ?PROJECT, #{wait => 60000}),
        ?assertMatch(#{status := ~"success", result := #{key := ~"main"}, error := null}, Done),
        {ok, Running} = permitio_policy_guards:associate_project(Client, ~"a|b", ?PROJECT),
        ?assertMatch(#{status := ~"processing", result := null, error := null}, Running),
        Body = #{~"project_id" => ~"shop"},
        ?assertEqual(
            [
                {~"POST", ~"/v2/policy_guards/scopes/a%7Cb/associate?wait=60", Body},
                {~"POST", ~"/v2/policy_guards/scopes/a%7Cb/associate", Body}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

disassociate_project_test() ->
    permitio_fixture:run(?NO_SCOPE, [{reply, 204, [], ~""}], fun(Client, Stub) ->
        ?assertEqual(ok, permitio_policy_guards:disassociate_project(Client, ~"a|b", ?PROJECT)),
        ?assertEqual(
            [
                {~"DELETE", ~"/v2/policy_guards/scopes/a%7Cb/disassociate", #{
                    ~"project_id" => ~"shop"
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% Rules

all_rules_reads_page_after_page_test() ->
    Plan = [{reply, 200, [rule(~"read")]}, {reply, 200, [rule(~"edit")]}, {reply, 200, []}],
    permitio_fixture:run(?NO_SCOPE, Plan, fun(Client, Stub) ->
        Iterator = permitio_policy_guards:all_rules(Client, ~"a|b", #{page => 2}),
        ?assertEqual([], permitio_fixture:sent(Stub)),
        {ok, Rules} = permitio_pages:to_list(Iterator),
        ?assertMatch([#{action_key := ~"read"}, #{action_key := ~"edit"}], Rules),
        ?assertEqual(
            [
                {~"GET", ~"/v2/policy_guards/scopes/a%7Cb/rules?page=2&per_page=100", none},
                {~"GET", ~"/v2/policy_guards/scopes/a%7Cb/rules?page=3&per_page=100", none},
                {~"GET", ~"/v2/policy_guards/scopes/a%7Cb/rules?page=4&per_page=100", none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

create_rule_test() ->
    Plan = [task(~"success", scope(~"main")), task(~"processing", null)],
    permitio_fixture:run(?NO_SCOPE, Plan, fun(Client, Stub) ->
        {ok, Done} =
            permitio_policy_guards:create_rule(Client, ~"a|b", rule(), #{wait => 1500}),
        ?assertMatch(#{task_id := ~"t", status := ~"success"}, Done),
        ?assertMatch(
            {ok, #{status := ~"processing", result := null}},
            permitio_policy_guards:create_rule(Client, ~"a|b", rule())
        ),
        Body = #{
            ~"resource_key" => ~"document",
            ~"action_key" => ~"read",
            ~"is_allowed" => true,
            ~"role_key" => ~"viewer"
        },
        ?assertEqual(
            [
                {~"POST", ~"/v2/policy_guards/scopes/a%7Cb/rules?wait=1.5", Body},
                {~"POST", ~"/v2/policy_guards/scopes/a%7Cb/rules", Body}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% The set of a rule that was read names the same rule again.
delete_rule_takes_the_sets_of_a_reply_test() ->
    Staff = #{key => ~"staff", attribute => ~"team", operator => ~"equals", value => ~"a"},
    Rule = (rule(~"read"))#{role_key => null, user_set => Staff},
    Plan = [{reply, 200, [Rule]}, {reply, 204, [], ~""}],
    permitio_fixture:run(?NO_SCOPE, Plan, fun(Client, Stub) ->
        {ok, #{items := [Read]}} = permitio_policy_guards:list_rules(Client, ~"a|b", #{page => 1}),
        ?assertMatch(#{role_key := null, resource_set := null, is_allowed := true}, Read),
        Item = maps:with([resource_key, action_key, user_set], Read),
        ?assertEqual(ok, permitio_policy_guards:delete_rule(Client, ~"a|b", Item)),
        ?assertEqual(
            {~"DELETE", ~"/v2/policy_guards/scopes/a%7Cb/rules", #{
                ~"resource_key" => ~"document",
                ~"action_key" => ~"read",
                ~"user_set" => #{
                    ~"key" => ~"staff",
                    ~"attribute" => ~"team",
                    ~"operator" => ~"equals",
                    ~"value" => ~"a"
                }
            }},
            lists:last(permitio_fixture:sent(Stub))
        )
    end).

%% Tasks

a_task_that_failed_is_no_error_test() ->
    Failed = #{
        task_id => ~"t",
        status => ~"failure",
        error => #{
            id => ~"e", title => ~"Failed", error_code => ~"UNEXPECTED_ERROR", message => ~"No shop"
        }
    },
    permitio_fixture:run(?NO_SCOPE, [{reply, 200, Failed}], fun(Client, _) ->
        ?assertMatch(
            {ok, #{status := ~"failure", result := null, error := #{message := ~"No shop"}}},
            permitio_policy_guards:associate_project(Client, ~"a", ?PROJECT)
        )
    end).

a_wait_of_zero_is_not_sent_test() ->
    Plan = [task(~"processing", null), task(~"processing", null)],
    permitio_fixture:run(?NO_SCOPE, Plan, fun(Client, Stub) ->
        Wait = #{wait => 0},
        {ok, _} = permitio_policy_guards:associate_project(Client, ~"a", ?PROJECT, Wait),
        {ok, _} = permitio_policy_guards:create_rule(Client, ~"a", rule(), Wait),
        ?assertMatch(
            [
                {~"POST", ~"/v2/policy_guards/scopes/a/associate", _},
                {~"POST", ~"/v2/policy_guards/scopes/a/rules", _}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

%% Without the wait on top, the time limit would end both calls.
the_wait_is_added_to_the_time_limit_test_() ->
    Slow = [{stall, 600}, task(~"success", scope(~"main"))],
    {timeout, 10, fun() ->
        permitio_fixture:run(?NO_SCOPE, [Slow, Slow], fun(Client, _) ->
            View = permitio:with_timeout(Client, 300),
            Wait = #{wait => 5000},
            {ok, _} = permitio_policy_guards:associate_project(View, ~"a", ?PROJECT, Wait),
            {ok, _} = permitio_policy_guards:create_rule(View, ~"a", rule(), Wait)
        end)
    end}.

%% What is refused, before a request is sent

refuses_test_() ->
    Text = "must be text as a binary, such as ~\"alice\"",
    Longest = "wait must be a number of milliseconds from 0 to 60000",
    [
        {Message, fun() ->
            permitio_fixture:run(?NO_SCOPE, [], fun(Client, Stub) ->
                {error, Error} = Call(Client),
                ?assertMatch(#{kind := invalid_argument}, Error),
                ?assertEqual(list_to_binary(Message), map_get(message, Error)),
                ?assertEqual([], permitio_fixture:sent(Stub))
            end)
        end}
     || {Call, Message} <- [
            {
                fun(Client) -> permitio_policy_guards:list_scopes(Client, #{size => 5}) end,
                "list_policy_guard_scopes: the options have no size"
            },
            {
                fun(Client) ->
                    permitio_policy_guards:list_rules(Client, ~"a", #{per_page => 0})
                end,
                "list_policy_guard_rules: per_page must be an integer from 1"
            },
            {
                fun(Client) -> permitio_policy_guards:list_rules(Client, ~"") end,
                "list_policy_guard_rules: policy_guard_scope_id is blank"
            },
            {
                fun(Client) -> permitio_policy_guards:get_scope(Client, main) end,
                "get_policy_guard_scope: policy_guard_scope_id " ++ Text
            },
            {
                fun(Client) -> permitio_policy_guards:create_scope(Client, #{}) end,
                "create_policy_guard_scope: scope needs the field key"
            },
            {
                fun(Client) ->
                    permitio_policy_guards:create_scope(Client, #{
                        key => ~"main", policy_guard_scope_details => [?PROJECT, #{id => ~"p"}]
                    })
                end,
                "create_policy_guard_scope: scope.policy_guard_scope_details[1] has no field id"
            },
            {
                fun(Client) -> permitio_policy_guards:delete_scope(Client, ~"a/b") end,
                "delete_policy_guard_scope: policy_guard_scope_id has a slash or a control "
                "character"
            },
            {
                fun(Client) ->
                    permitio_policy_guards:disassociate_project(Client, ~"a", ~"shop")
                end,
                "disassociate_policy_guard_scope: project must be a map"
            },
            {
                fun(Client) ->
                    permitio_policy_guards:delete_rule(Client, ~"a", #{resource_key => ~"document"})
                end,
                "delete_policy_guard_rule: rule needs the field action_key"
            },
            %% Only a rule that is created says whether it allows.
            {
                fun(Client) -> permitio_policy_guards:delete_rule(Client, ~"a", rule()) end,
                "delete_policy_guard_rule: rule has no field is_allowed"
            },
            {
                create_rule(maps:remove(is_allowed, rule()), #{}),
                "create_policy_guard_rule: rule needs the field is_allowed"
            },
            {
                create_rule((rule())#{is_allowed => ~"true"}, #{}),
                "create_policy_guard_rule: rule.is_allowed must be true or false"
            },
            {
                create_rule((rule())#{user_set => ~"staff"}, #{}),
                "create_policy_guard_rule: rule.user_set must be a map"
            },
            {create_rule(rule(), #{wait => 60001}), "create_policy_guard_rule: " ++ Longest},
            {create_rule(rule(), #{wait => 1.5}), "create_policy_guard_rule: " ++ Longest},
            {associate(#{wait => -1}), "associate_policy_guard_scope: " ++ Longest},
            {associate(#{waits => 1}), "associate_policy_guard_scope: the options have no waits"},
            {associate(5000), "associate_policy_guard_scope: the options must be a map"}
        ]
    ].

create_rule(Rule, Options) ->
    fun(Client) -> permitio_policy_guards:create_rule(Client, ~"a", Rule, Options) end.

associate(Options) ->
    fun(Client) ->
        permitio_policy_guards:associate_project(Client, ~"a", ?PROJECT, Options)
    end.

rule() ->
    #{
        resource_key => ~"document",
        action_key => ~"read",
        is_allowed => true,
        role_key => ~"viewer"
    }.

%% Replies

%% The API writes its IDs without dashes.
scope(Key) ->
    #{
        id => ~"35e2a6ea1d3942bd8af03cfed98eb156",
        key => Key,
        organization_id => ~"o",
        policy_guard_scope_details => [?PROJECT]
    }.

rule(Action) ->
    #{
        id => ~"1",
        scope_id => ~"2",
        organization_id => ~"o",
        resource_key => ~"document",
        action_key => Action,
        is_allowed => true,
        role_key => ~"viewer"
    }.

task(Status, Result) ->
    {reply, 200, #{task_id => ~"t", status => Status, result => Result}}.
