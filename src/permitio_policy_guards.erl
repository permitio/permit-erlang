-module(permitio_policy_guards).
-moduledoc """
Policy guards, which set permissions for several projects at once and lock them there. A guard scope
names the projects, and its rules are the permissions.

```erlang
{ok, _} = permitio_policy_guards:create_scope(my_permit, #{
    key => ~"company", policy_guard_scope_details => [#{project_id => ~"shop"}]
}),
{ok, #{status := ~"success"}} = permitio_policy_guards:create_rule(
    my_permit,
    ~"company",
    #{
        resource_key => ~"document",
        action_key => ~"read",
        role_key => ~"viewer",
        is_allowed => true
    },
    #{wait => 10_000}
).
```

A function for one guard scope takes the key or the ID of the scope.

Guards belong to the organization of the API key. The project and the environment of the client do
not apply. The calls need an API key of the organization with admin access. With the key of a
project or an environment, the lists of guard scopes are empty and give no error, also when there is
a scope. The kind of the error of the other calls is then `forbidden` or `not_found`.

Early access: the API can change, and this module with it, also in a minor release.
""".

-export([list_scopes/1, list_scopes/2, all_scopes/1, all_scopes/2]).
-export([get_scope/2, create_scope/2, delete_scope/2]).
-export([associate_project/3, associate_project/4, disassociate_project/3]).
-export([list_rules/2, list_rules/3, all_rules/2, all_rules/3]).
-export([create_rule/3, create_rule/4, delete_rule/3]).
-export_type([list_options/0]).

-doc """
The options of the lists of guard scopes and of rules. All can be left out.

- `page`: the number of the page, from 1. An iterator starts there. Default: 1.
- `per_page`: how many items a page has, at most 100. Default: 30, and 100 for an iterator.
""".
-type list_options() :: #{
    page => pos_integer(),
    per_page => pos_integer()
}.

-doc """
Returns the first page of the guard scopes, as `list_scopes/2` does.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec list_scopes(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:policy_guard_scope_read())}
    | {error, permitio:error()}.
list_scopes(Client) ->
    list_scopes(Client, #{}).

-doc """
Returns one page of the guard scopes.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec list_scopes(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:policy_guard_scope_read())}
    | {error, permitio:error()}.
list_scopes(Client, Options) ->
    permitio_call:page(Client, list_scopes_request(Options)).

-doc """
Returns an iterator over all guard scopes, as `all_scopes/2` does.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec all_scopes(permitio:client()) ->
    permitio_pages:iterator(permitio_models:policy_guard_scope_read()).
all_scopes(Client) ->
    all_scopes(Client, #{}).

-doc """
Returns an iterator over all guard scopes. Read it with `m:permitio_pages`.

A wrong option is an error of the first page.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec all_scopes(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:policy_guard_scope_read()).
all_scopes(Client, Options) ->
    permitio_call:all(Client, list_scopes_request(Options)).

list_scopes_request(Options) ->
    #{
        operation => ~"list_policy_guard_scopes",
        method => get,
        path => ~"/v2/policy_guards/scopes",
        options => {[], Options},
        reply => {model, policy_guard_scope_read}
    }.

-doc """
Returns a guard scope. The kind of the error is `not_found` if there is no such guard scope.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec get_scope(permitio:client(), Scope :: binary()) ->
    {ok, permitio_models:policy_guard_scope_read()} | {error, permitio:error()}.
get_scope(Client, Scope) ->
    permitio_call:run(Client, #{
        operation => ~"get_policy_guard_scope",
        method => get,
        path => ~"/v2/policy_guards/scopes/{policy_guard_scope_id}",
        args => #{policy_guard_scope_id => Scope},
        reply => {model, policy_guard_scope_read}
    }).

-doc """
Creates a guard scope. An organization has at most one. Returns the scope as the API stored it.

The kind of the error is:

- `conflict` if the organization already has a guard scope.
- `not_found` if there is no such project.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec create_scope(permitio:client(), permitio_models:policy_guard_scope_create()) ->
    {ok, permitio_models:policy_guard_scope_read()} | {error, permitio:error()}.
create_scope(Client, Scope) ->
    permitio_call:run(Client, #{
        operation => ~"create_policy_guard_scope",
        method => post,
        path => ~"/v2/policy_guards/scopes",
        body => {{model, policy_guard_scope_create}, ~"scope", Scope},
        reply => {model, policy_guard_scope_read}
    }).

-doc """
Deletes a guard scope. After this, no project of the organization is guarded. The permissions that
its rules gave stay in the projects: see `delete_rule/3`.

The kind of the error is `not_found` if there is no such guard scope. If the call was sent again
after a failure, a guard scope that is gone by then counts as deleted.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec delete_scope(permitio:client(), Scope :: binary()) -> ok | {error, permitio:error()}.
delete_scope(Client, Scope) ->
    permitio_call:run(Client, #{
        operation => ~"delete_policy_guard_scope",
        method => delete,
        path => ~"/v2/policy_guards/scopes/{policy_guard_scope_id}",
        args => #{policy_guard_scope_id => Scope}
    }).

-doc """
Adds a project to a guard scope and does not wait for the end, as `associate_project/4` does without
options.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec associate_project(
    permitio:client(), Scope :: binary(), permitio_models:policy_guard_scope_associate()
) -> {ok, permitio_models:task_result_policy_guard_scope_read()} | {error, permitio:error()}.
associate_project(Client, Scope, Project) ->
    associate_project(Client, Scope, Project, #{}).

-doc """
Adds a project to a guard scope. The API does this in a task. Returns the task, with the guard scope
if it is done. `get_scope/2` gives the projects of the scope, and this one does not.

Check the `status` of the task. A task that failed, or is not done when the wait ends, is not an
error of the call.

`wait` is how long the API waits for the end of the task before it answers, in milliseconds, at most
60000. It is added to the time limit of the call. Default: 0.

The kind of the error is:

- `conflict` if the guard scope already has the project.
- `not_found` if there is no such guard scope or project.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec associate_project(
    permitio:client(),
    Scope :: binary(),
    permitio_models:policy_guard_scope_associate(),
    #{wait => 0..60_000}
) -> {ok, permitio_models:task_result_policy_guard_scope_read()} | {error, permitio:error()}.
associate_project(Client, Scope, Project, Options) ->
    permitio_call:run(Client, #{
        operation => ~"associate_policy_guard_scope",
        method => post,
        path => ~"/v2/policy_guards/scopes/{policy_guard_scope_id}/associate",
        args => #{policy_guard_scope_id => Scope},
        options => {[{wait, wait_not_zero}], Options},
        body => {{model, policy_guard_scope_associate}, ~"project", Project},
        reply => {model, task_result_policy_guard_scope_read}
    }).

-doc """
Removes a project from a guard scope. The permissions that the rules gave stay in the project: see
`delete_rule/3`.

The kind of the error is `not_found` if there is no such guard scope or project. An earlier attempt
of the same call may have removed the project, so `not_found` can mean that too.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec disassociate_project(
    permitio:client(), Scope :: binary(), permitio_models:policy_guard_scope_associate()
) -> ok | {error, permitio:error()}.
disassociate_project(Client, Scope, Project) ->
    permitio_call:run(Client, #{
        operation => ~"disassociate_policy_guard_scope",
        method => delete,
        path => ~"/v2/policy_guards/scopes/{policy_guard_scope_id}/disassociate",
        args => #{policy_guard_scope_id => Scope},
        body => {{model, policy_guard_scope_associate}, ~"project", Project}
    }).

-doc """
Returns the first page of the rules of a guard scope, as `list_rules/3` does.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec list_rules(permitio:client(), Scope :: binary()) ->
    {ok, permitio_pages:page(permitio_models:policy_guard_rule_read())}
    | {error, permitio:error()}.
list_rules(Client, Scope) ->
    list_rules(Client, Scope, #{}).

-doc """
Returns one page of the rules of a guard scope. The kind of the error is `not_found` if there is no
such guard scope.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec list_rules(permitio:client(), Scope :: binary(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:policy_guard_rule_read())}
    | {error, permitio:error()}.
list_rules(Client, Scope, Options) ->
    permitio_call:page(Client, list_rules_request(Scope, Options)).

-doc """
Returns an iterator over all rules of a guard scope, as `all_rules/3` does.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec all_rules(permitio:client(), Scope :: binary()) ->
    permitio_pages:iterator(permitio_models:policy_guard_rule_read()).
all_rules(Client, Scope) ->
    all_rules(Client, Scope, #{}).

-doc """
Returns an iterator over all rules of a guard scope. Read it with `m:permitio_pages`.

A wrong option is an error of the first page, and so is a guard scope that does not exist.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec all_rules(permitio:client(), Scope :: binary(), list_options()) ->
    permitio_pages:iterator(permitio_models:policy_guard_rule_read()).
all_rules(Client, Scope, Options) ->
    permitio_call:all(Client, list_rules_request(Scope, Options)).

list_rules_request(Scope, Options) ->
    #{
        operation => ~"list_policy_guard_rules",
        method => get,
        path => ~"/v2/policy_guards/scopes/{policy_guard_scope_id}/rules",
        args => #{policy_guard_scope_id => Scope},
        options => {[], Options},
        reply => {model, policy_guard_rule_read}
    }.

-doc """
Creates a rule and does not wait for the end, as `create_rule/4` does without options.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec create_rule(
    permitio:client(), Scope :: binary(), permitio_models:policy_guard_rule_create()
) -> {ok, permitio_models:task_result_policy_guard_scope_read()} | {error, permitio:error()}.
create_rule(Client, Scope, Rule) ->
    create_rule(Client, Scope, Rule, #{}).

-doc """
Creates a rule, which allows or denies a permission in every project of the guard scope and locks it
there. The API does this in a task. Returns the task, with the guard scope if it is done.
`get_scope/2` gives the projects of the scope, and this one does not.

Check the `status` of the task. A task that failed, or is not done when the wait ends, is not an
error of the call.

`wait` is how long the API waits for the end of the task before it answers, in milliseconds, at most
60000. It is added to the time limit of the call. Default: 0.

Permit applies the rule to the environments in a background task, which can end after the reply.
Before you rely on the rule, check that the permission is as you want it in each environment of the
projects, for example with `permitio_roles:get/2` for a role or with
`permitio_condition_set_rules:list/2` for a user set.

The rule needs a role or a user set, not both, also if it has a resource set. Use only letters,
digits, `-` and `_` in its keys and in the names of its attributes. Give the name of an attribute
alone, without `user.` or `resource.` before it, as
`t:permitio_models:policy_guard_condition_set/0` says.

The kind of the error is:

- `conflict` if the scope already has this rule, also with another `is_allowed`, or one that only
  has a set more. Delete that rule first.
- `not_found` if there is no such guard scope.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec create_rule(
    permitio:client(),
    Scope :: binary(),
    permitio_models:policy_guard_rule_create(),
    #{wait => 0..60_000}
) -> {ok, permitio_models:task_result_policy_guard_scope_read()} | {error, permitio:error()}.
create_rule(Client, Scope, Rule, Options) ->
    permitio_call:run(Client, #{
        operation => ~"create_policy_guard_rule",
        method => post,
        path => ~"/v2/policy_guards/scopes/{policy_guard_scope_id}/rules",
        args => #{policy_guard_scope_id => Scope},
        options => {[{wait, wait_not_zero}], Options},
        body => {{model, policy_guard_rule_create}, ~"rule", Rule},
        reply => {model, task_result_policy_guard_scope_read}
    }).

-doc """
Deletes the rule for a permission. Name the role, or both the user set and the resource set, as the
rule has them. If a set is left out, the API can delete a rule that has one.

This does not undo what the rule did. A permission that it gave stays in the projects. To take it
away, use `permitio_roles:remove_permissions/3` or `permitio_condition_set_rules:delete/2` in each
environment.

The kind of the error is `not_found` if there is no such guard scope or rule. An earlier attempt of
the same call may have deleted the rule, so `not_found` can mean that too.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec delete_rule(permitio:client(), Scope :: binary(), permitio_models:policy_guard_rule_item()) ->
    ok | {error, permitio:error()}.
delete_rule(Client, Scope, Rule) ->
    permitio_call:run(Client, #{
        operation => ~"delete_policy_guard_rule",
        method => delete,
        path => ~"/v2/policy_guards/scopes/{policy_guard_scope_id}/rules",
        args => #{policy_guard_scope_id => Scope},
        body => {{model, policy_guard_rule_item}, ~"rule", Rule}
    }).
