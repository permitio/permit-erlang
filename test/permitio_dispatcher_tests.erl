-module(permitio_dispatcher_tests).
-moduledoc false.
-include_lib("eunit/include/eunit.hrl").

%% Which function is called, and with what.
calls_the_function_of_the_operation_test_() ->
    [
        {Title, ?_assertEqual({Module, Function, [client | Arguments]}, called(Do, Args))}
     || {Title, Do, Args, {Module, Function, Arguments}} <- [
            {"keys of the path, then the body with the names of the SDK", ~"users.assignRole",
                #{
                    ~"path" => #{~"user_id" => ~"ann"},
                    ~"body" => #{~"role" => ~"editor", ~"tenant" => ~"acme"}
                },
                {permitio_users, assign_role, [~"ann", #{role => ~"editor", tenant => ~"acme"}]}},
            {"a field with another name in the SDK", ~"relationshipTuples.create",
                #{~"body" => #{~"object" => ~"document:1", ~"relation" => ~"parent"}},
                {permitio_relationship_tuples, create, [
                    #{object_key => ~"document:1", relation => ~"parent"}
                ]}},
            {"a list of models", ~"users.bulkCreate", #{~"body" => [#{~"key" => ~"ann"}]},
                {permitio_users, bulk_create, [[#{key => ~"ann"}]]}},
            {"free data keeps its names", ~"users.create",
                #{~"body" => #{~"key" => ~"ann", ~"attributes" => #{~"key" => #{~"a" => null}}}},
                {permitio_users, create, [
                    #{key => ~"ann", attributes => #{~"key" => #{~"a" => null}}}
                ]}},
            {"no option", ~"tenants.list", #{}, {permitio_tenants, list, []}},
            {"filters, attributes and the page", ~"tenants.list",
                #{~"query" => #{~"attr_tier" => ~"gold", ~"search" => null, ~"page" => 2}},
                {permitio_tenants, list, [
                    #{attributes => #{~"tier" => ~"gold"}, search => null, page => 2}
                ]}},
            {"a wait in milliseconds", ~"environments.startCopy",
                #{
                    ~"path" => #{~"proj_id" => ~"p", ~"env_id" => ~"e"},
                    ~"body" => #{},
                    ~"query" => #{~"wait" => 0.25}
                },
                {permitio_environments, start_copy, [~"p", ~"e", #{}, #{wait => 250}]}},
            {"an option with another name in the SDK", ~"roleAssignments.bulkAssign",
                #{~"body" => [], ~"query" => #{~"missing_user_policy" => ~"fail"}},
                {permitio_role_assignments, bulk_assign, [[], #{missing_users => ~"fail"}]}},
            {"access requests of one user", ~"accessRequests.get",
                #{
                    ~"path" => #{
                        ~"elements_config_id" => ~"c",
                        ~"user_id" => ~"ann",
                        ~"tenant_id" => ~"acme",
                        ~"access_request_id" => ~"r"
                    }
                },
                {permitio_access_requests, get, [
                    #{config => ~"c", user => ~"ann", tenant => ~"acme"}, ~"r"
                ]}},
            {"a check", ~"permit.check",
                #{
                    ~"body" => #{
                        ~"user" => ~"ann",
                        ~"action" => ~"read",
                        ~"resource" => #{~"type" => ~"document"},
                        ~"context" => #{~"ip" => ~"::1"}
                    }
                },
                {permitio, check, [
                    ~"ann", ~"read", #{type => ~"document"}, #{context => #{~"ip" => ~"::1"}}
                ]}},
            {"a check of a URL", ~"permit.checkUrl",
                #{
                    ~"body" => #{
                        ~"user" => #{~"key" => ~"ann"},
                        ~"http_method" => ~"GET",
                        ~"url" => ~"/a",
                        ~"tenant" => ~"acme"
                    }
                },
                {permitio, check_url, [
                    #{key => ~"ann"}, #{method => ~"GET", url => ~"/a"}, ~"acme"
                ]}},
            {"permissions of a user", ~"permit.getUserPermissions",
                #{~"body" => #{~"user" => ~"ann", ~"tenants" => [~"acme"]}},
                {permitio, get_user_permissions, [~"ann", #{tenants => [~"acme"]}]}},
            {"the filters of a user's permissions can miss", ~"permit.getUserPermissions",
                #{~"body" => #{~"user" => ~"ann"}}, {permitio, get_user_permissions, [~"ann"]}},
            {"a search, with names inside the objects of the body", ~"authZen.searchSubjects",
                #{
                    ~"body" => #{
                        ~"subject" => #{~"type" => ~"user"},
                        ~"action" => #{~"name" => ~"read"},
                        ~"resource" => #{
                            ~"type" => ~"document",
                            ~"id" => ~"1",
                            ~"properties" => #{~"tenant" => ~"acme", ~"size" => 1}
                        }
                    }
                },
                {permitio_authzen, search_subjects, [
                    ~"user",
                    ~"read",
                    #{
                        type => ~"document",
                        id => ~"1",
                        tenant => ~"acme",
                        properties => #{~"size" => 1}
                    }
                ]}},
            {"empty properties where the SDK takes a type", ~"authZen.searchResources",
                #{
                    ~"body" => #{
                        ~"subject" => #{~"type" => ~"user", ~"id" => ~"ann"},
                        ~"action" => #{~"name" => ~"read"},
                        ~"resource" => #{~"type" => ~"document", ~"properties" => #{}}
                    }
                },
                {permitio_authzen, search_resources, [
                    #{type => ~"user", id => ~"ann"}, ~"read", ~"document"
                ]}},
            {"properties that have only the tenant", ~"authZen.evaluations",
                #{
                    ~"body" => #{
                        ~"evaluations" => [
                            #{
                                ~"action" => #{~"name" => ~"read"},
                                ~"resource" => #{
                                    ~"type" => ~"document",
                                    ~"properties" => #{~"tenant" => ~"acme"}
                                }
                            }
                        ]
                    }
                },
                {permitio_authzen, evaluations, [
                    [#{action => ~"read", resource => #{type => ~"document", tenant => ~"acme"}}]
                ]}},
            {"a token in place of the API key", ~"elements.getAccessRequest",
                #{
                    ~"path" => #{~"elements_config_id" => ~"c", ~"access_request_id" => ~"r"},
                    ~"token" => ~"t"
                },
                {permitio_elements, get_access_request, [~"c", ~"t", ~"r"]}}
        ]
    ].

filter_objects_gives_the_resource_of_an_object_test() ->
    Object = #{~"type" => ~"document", ~"key" => ~"1"},
    Args = #{
        ~"body" => #{
            ~"user" => ~"ann",
            ~"action" => ~"read",
            ~"objects" => [Object],
            ~"context" => #{~"a" => 1}
        }
    },
    {permitio, filter_objects, [client, ~"ann", ~"read", [Object], Options]} =
        called(~"permit.filterObjects", Args),
    #{resource := ResourceOf, context := #{~"a" := 1}} = Options,
    ?assertEqual(#{type => ~"document", key => ~"1"}, ResourceOf(Object)).

reads_the_marks_test_() ->
    [
        {Text, fun() ->
            {_, _, [client, #{attributes := #{~"a" := Read}}]} = attribute(json:decode(Text)),
            ?assertEqual(Expected, Read)
        end}
     || {Text, Expected} <- [
            {~"{\"$int\": \"9007199254740993\"}", 9007199254740993},
            {~"{\"$float\": \"1.0\"}", 1.0},
            {~"{\"$float\": \"1e20\"}", 1.0e20},
            {~"{\"$float\": \"-2.5e-3\"}", -0.0025},
            {~"{\"$bytes\": \"/w==\"}", <<255>>},
            {~"{\"$data\": {\"$int\": {\"$int\": \"1\"}}}", #{~"$int" => 1}},
            {~"[{\"$int\": \"1\"}, null]", [1, null]},
            {~"{\"\": 1}", #{~"" => 1}},
            {~"{\"$a\": 1, \"$b\": 2}", #{~"$a" => 1, ~"$b" => 2}}
        ]
    ].

erlang_has_no_infinite_number_test_() ->
    [
        ?_assertThrow({unsupported, ~"finite_numbers"}, attribute(#{~"$float" => Text}))
     || Text <- [~"nan", ~"inf", ~"-inf"]
    ].

gives_the_result_with_the_names_of_the_api_test_() ->
    [
        {Title, ?_assertEqual(Expected, returned(Do, Result))}
     || {Title, Do, Result, Expected} <- [
            {"nothing", ~"users.delete", ok, {ok, null}},
            {"a model", ~"relationshipTuples.create", {ok, #{object_key => ~"document:1"}},
                {ok, #{~"object" => ~"document:1"}}},
            {"a page", ~"users.list",
                {ok, #{items => [#{key => ~"ann"}], total_count => 1, page_count => null}},
                {ok, #{items => [#{~"key" => ~"ann"}], total_count => 1, page_count => null}}},
            {"a hidden value", ~"users.get",
                {ok, #{key => ~"ann", attributes => fun() -> #{~"a" => 1} end}},
                {ok, #{~"key" => ~"ann", ~"attributes" => #{~"a" => 1}}}},
            {"free data that looks like a mark", ~"users.get",
                {ok, #{attributes => #{~"$int" => ~"1"}}},
                {ok, #{~"attributes" => #{~"$data" => #{~"$int" => ~"1"}}}}},
            {"a user and whether it is new", ~"users.sync",
                {ok, #{user => #{key => ~"ann"}, created => true}},
                {ok, #{~"user" => #{~"key" => ~"ann"}, ~"created" => true}}},
            {"the scope", ~"permit.getScope", {ok, #{project => ~"p", environment => null}},
                {ok, #{project => ~"p", environment => null}}},
            {"an error", ~"users.get",
                {error, #{
                    kind => api,
                    operation => ~"get_user",
                    message => ~"get_user: status 400",
                    status => 400,
                    additional_info => #{~"a" => 1}
                }},
                {fail, #{
                    kind => api,
                    message => ~"get_user: status 400",
                    status => 400,
                    details => #{~"a" => 1}
                }}},
            {"an error whose texts the SDK hides", ~"users.get",
                {error, #{
                    kind => api,
                    message => ~"m",
                    detail => fun() -> ~"d" end,
                    additional_info => fun() -> #{~"a" => 1} end
                }},
                {fail, #{kind => api, message => ~"m", details => #{~"a" => 1}}}}
        ]
    ].

%% A mistake in a case must not look like a result of the SDK.
finds_a_mistake_in_the_arguments_test_() ->
    [
        {Title, ?_assertEqual({error, Text}, dispatch(Do, Args))}
     || {Title, Do, Args, Text} <- [
            {"operation", ~"users.assign", #{}, ~"no operation users.assign"},
            {"part", ~"users.get", #{~"paths" => #{}}, ~"the arguments have no paths"},
            {"key of the path", ~"users.get", #{~"path" => #{~"user" => ~"ann"}},
                ~"the path has no user"},
            {"missing key of the path", ~"users.get", #{}, ~"the path needs user_id"},
            {"missing body", ~"users.create", #{}, ~"the arguments need a body"},
            {"body of a call without one", ~"users.get",
                #{~"path" => #{~"user_id" => ~"ann"}, ~"body" => #{}},
                ~"the arguments have no body"},
            {"token of a call without one", ~"users.get",
                #{~"path" => #{~"user_id" => ~"ann"}, ~"token" => ~"t"},
                ~"the arguments have no token"},
            {"parameter", ~"users.list", #{~"query" => #{~"attr_a" => 1}},
                ~"the query has no attr_a"},
            {"name in the body", ~"permit.check", #{~"body" => #{~"users" => ~"ann"}},
                ~"the body has no users"},
            {"name in an object of the body", ~"authZen.searchSubjects",
                #{~"body" => #{~"subject" => #{~"type" => ~"user", ~"id" => ~"ann"}}},
                ~"the body has no subject"},
            {"missing name in the body", ~"permit.getUserTenants", #{~"body" => #{}},
                ~"the body needs user"},
            {"field of a model", ~"users.create", #{~"body" => #{~"name" => ~"ann"}},
                ~"UserCreate has no name"},
            {"mark", ~"users.create", #{~"body" => #{~"attributes" => #{~"$text" => ~"a"}}},
                ~"no mark $text"}
        ]
    ].

only_a_list_has_an_iterator_test() ->
    ?assertEqual(
        {error, ~"users.get has no iterator"},
        permitio_dispatcher:iterate(
            client,
            ~"users.get",
            #{
                ~"path" => #{~"user_id" => ~"ann"}
            },
            null
        )
    ).

%% The items that the iterator gave, and whether it ended.
reads_an_iterator_test_() ->
    [
        {Title, ?_assertEqual(Expected, iterate(Take, Pages))}
     || {Title, Take, Pages, Expected} <- [
            {"all", null, [[~"a", ~"b"], [~"c"]], {ok, [~"a", ~"b", ~"c"], true}},
            {"none", 0, [[~"a"]], {ok, [], false}},
            {"a part of a page", 1, [[~"a", ~"b"]], {ok, [~"a"], false}},
            {"more than there are", 5, [[~"a"]], {ok, [~"a"], true}},
            {"an error on the way", null, [[~"a"], error],
                {fail, #{kind => server, message => ~"m"}}}
        ]
    ].

calls_the_iterator_of_the_list_test_() ->
    [
        ?_assertThrow(
            {called, permitio_role_assignments, all_detailed, [client]},
            permitio_dispatcher:iterate(
                client, ~"roleAssignments.listDetailed", #{}, null, fun called/3
            )
        ),
        ?_assertThrow(
            {called, permitio_users, get_assigned_roles, [client, ~"ann", #{tenant := ~"acme"}]},
            permitio_dispatcher:iterate(
                client,
                ~"users.getAssignedRoles",
                #{~"query" => #{~"user" => ~"ann", ~"tenant" => ~"acme"}},
                null,
                fun called/3
            )
        )
    ].

opens_a_client_with_the_settings_of_a_case_test() ->
    {ok, Client} = permitio_dispatcher:open(#{
        ~"api_key" => ~"permit_key_FAKEFAKEFAKE",
        ~"api_url" => ~"http://127.0.0.1:1",
        ~"pdp_url" => ~"http://127.0.0.1:2",
        ~"timeout_ms" => 1000,
        ~"api_timeout_ms" => 2000,
        ~"pdp_timeout_ms" => 3000,
        ~"retry" => #{~"attempts" => 4, ~"backoff_ms" => 1},
        ~"scope" => #{~"project" => ~"p", ~"environment" => ~"e"},
        ~"facts_via_pdp" => true,
        ~"wait_for_sync" => #{~"ms" => 1500, ~"policy" => ~"fail"},
        ~"default_tenant" => null,
        ~"context" => #{~"a" => 1},
        ~"log" => true
    }),
    {ok, Settings} = permitio_client:settings(Client, 1000),
    ok = permitio:stop(Client),
    ?assertMatch(
        #{
            timeouts := #{api := 2000, pdp := 3000},
            max_retries := 3,
            max_backoff := 1,
            scope := #{project := ~"p", environment := ~"e"},
            facts_via_pdp := true,
            wait_for_sync := {1500, fail},
            default_tenant := none,
            logger := Logger
        } when is_function(Logger, 2),
        Settings
    ).

gives_a_setting_to_the_sdk_as_it_is_test_() ->
    [
        {Name,
            ?_assertThrow(
                {called, permitio, start_link, [Options]},
                permitio_dispatcher:open(#{Name => Value}, fun called/3)
            )}
     || {Name, Value, Options} <- [
            {~"ca_file", ~"/etc/ssl/ca.pem", #{ca_file => ~"/etc/ssl/ca.pem"}},
            {~"proxy", #{~"url" => ~"http://127.0.0.1:3"}, #{
                api_proxy => ~"http://127.0.0.1:3", pdp_proxy => ~"http://127.0.0.1:3"
            }},
            {~"context", #{~"$data" => #{~"$int" => ~"1"}}, #{context => #{~"$int" => ~"1"}}},
            {~"context", #{~"a" => null}, #{context => #{~"a" => null}}},
            {~"timeout_ms", 0, #{timeout => 0}}
        ]
    ].

%% The options for a proxy take its address alone.
erlang_has_no_login_for_a_proxy_test() ->
    ?assertThrow(
        {unsupported, ~"proxy_login"},
        permitio_dispatcher:open(#{
            ~"proxy" => #{~"url" => ~"http://127.0.0.1:3", ~"user" => ~"a", ~"password" => ~"b"}
        })
    ).

no_retries_and_a_wait_without_a_policy_test() ->
    {ok, Client} = permitio_dispatcher:open(#{
        ~"api_key" => ~"k",
        ~"pdp_url" => ~"http://127.0.0.1:2",
        ~"retry" => false,
        ~"facts_via_pdp" => true,
        ~"wait_for_sync" => #{~"ms" => 0},
        ~"log" => false
    }),
    {ok, Settings} = permitio_client:settings(Client, 1000),
    ok = permitio:stop(Client),
    ?assertMatch(#{max_retries := 0, wait_for_sync := {0, default}, logger := none}, Settings).

a_client_that_the_sdk_refuses_is_a_failure_test() ->
    ?assertMatch(
        {fail, #{kind := invalid_config, message := <<"start_link: ", _/binary>>}},
        permitio_dispatcher:open(#{~"api_key" => ~"k", ~"api_url" => ~"ftp://a"})
    ).

finds_a_mistake_in_the_settings_test_() ->
    [
        ?_assertEqual({error, Text}, permitio_dispatcher:open(#{Name => Value}))
     || {Name, Value, Text} <- [
            {~"api_keys", ~"k", ~"no setting api_keys with this value"},
            {~"retry", true, ~"no setting retry with this value"},
            {
                ~"wait_for_sync",
                #{~"ms" => 1, ~"policy" => ~"never"},
                ~"no setting wait_for_sync with this value"
            },
            {~"scope", #{~"env" => ~"e"}, ~"the scope has no env"}
        ]
    ].

%% Helpers

%% What the dispatcher calls, in place of the call.
called(Do, Args) ->
    try permitio_dispatcher:dispatch(client, Do, Args, fun called/3) of
        Answer -> Answer
    catch
        throw:{called, Module, Function, Arguments} -> {Module, Function, Arguments}
    end.

called(Module, Function, Arguments) ->
    throw({called, Module, Function, Arguments}).

attribute(Value) ->
    called(~"users.create", #{~"body" => #{~"attributes" => #{~"a" => Value}}}).

%% The answer if the function of the SDK returns this.
returned(Do, Result) ->
    #{Do := Args} = #{
        ~"users.delete" => #{~"path" => #{~"user_id" => ~"ann"}},
        ~"users.get" => #{~"path" => #{~"user_id" => ~"ann"}},
        ~"users.list" => #{},
        ~"users.sync" => #{~"body" => #{}},
        ~"relationshipTuples.create" => #{~"body" => #{}},
        ~"permit.getScope" => #{}
    },
    permitio_dispatcher:dispatch(client, Do, Args, fun(_, _, _) -> Result end).

dispatch(Do, Args) ->
    permitio_dispatcher:dispatch(client, Do, Args, fun called/3).

%% Reads pages of users with these keys.
iterate(Take, Pages) ->
    Apply = fun
        (permitio_users, all, [client]) -> Pages;
        (permitio_pages, next, [[]]) -> done;
        (permitio_pages, next, [[error | _]]) -> {error, #{kind => server, message => ~"m"}};
        (permitio_pages, next, [[Page | Rest]]) -> {ok, [#{key => Key} || Key <- Page], Rest}
    end,
    case permitio_dispatcher:iterate(client, ~"users.list", #{}, Take, Apply) of
        {ok, Items, Done} -> {ok, [Key || #{~"key" := Key} <- Items], Done};
        Other -> Other
    end.
