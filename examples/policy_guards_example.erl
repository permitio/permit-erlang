-module(policy_guards_example).
-moduledoc """
Guards two projects, locks a permission in all of their environments, and deletes the guard scope
again.

Policy guards are early access. The client needs an API key of the organization with admin access,
and the organization has no guard scope yet. The environments of the projects `shop` and `blog` have
the role `viewer`, and the resource `document` with the action `read`.

Take projects for tests: the permission stays in them when the scope is deleted.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    {ok, _} = permitio_policy_guards:create_scope(Permit, #{
        key => ~"company", policy_guard_scope_details => [#{project_id => ~"shop"}]
    }),
    Blog = #{project_id => ~"blog"},
    print(permitio_policy_guards:associate_project(Permit, ~"company", Blog, #{wait => 10_000})),
    {ok, #{policy_guard_scope_details := Projects}} =
        permitio_policy_guards:get_scope(Permit, ~"company"),
    io:format("guarded projects: ~p~n", [[Id || #{project_id := Id} <- Projects]]),

    Permission = #{resource_key => ~"document", action_key => ~"read", role_key => ~"viewer"},
    Rule = Permission#{is_allowed => true},
    print(permitio_policy_guards:create_rule(Permit, ~"company", Rule, #{wait => 10_000})),
    {ok, Rules} = permitio_pages:to_list(permitio_policy_guards:all_rules(Permit, ~"company")),
    [
        io:format("~ts ~ts: ~ts, allowed: ~p~n", [Action, Resource, Role, IsAllowed])
     || #{
            action_key := Action,
            resource_key := Resource,
            role_key := <<Role/binary>>,
            is_allowed := IsAllowed
        } <- Rules
    ],

    %% These unlock the permission and do not take it away.
    ok = permitio_policy_guards:delete_rule(Permit, ~"company", Permission),
    ok = permitio_policy_guards:disassociate_project(Permit, ~"company", Blog),
    permitio_policy_guards:delete_scope(Permit, ~"company").

%% A task that failed, or is not done yet, is not an error of the call.
print({ok, #{status := ~"failure", error := #{message := Message}}}) ->
    io:format("the task failed: ~ts~n", [Message]);
print({ok, #{status := Status}}) ->
    io:format("the task: ~ts~n", [Status]).
