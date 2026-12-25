-module(permitio_environments).
-moduledoc """
The environments of a project.

```erlang
{ok, _} = permitio_environments:create(my_permit, ~"shop", #{key => ~"dev", name => ~"Dev"}),
{ok, _} = permitio_environments:copy(my_permit, ~"shop", ~"staging", #{
    target_environment => #{existing => ~"dev"}
}).
```

Each function takes the project and the environment that it acts on, as their keys or IDs. The scope
of the client does not matter here.

An API key of the organization works for every project, and the key of a project for the
environments of that project. The key of an environment works only for that environment, and cannot
create or copy one. A change needs a key with write or admin access.

No print or log shows the settings of an environment in a reply. Open them with
`permitio:reveal/1`.
""".

-export([list/2, list/3, all/2, all/3, get/3, create/3, update/4, delete/3, stats/3]).
-export([copy/4, start_copy/4, start_copy/5, get_copy_result/4, get_copy_result/5]).
-export_type([list_options/0]).

-doc """
The options of `list/3` and `all/3`. All can be left out.

- `page`: the number of the page, from 1. `all/3` starts there. Default: 1.
- `per_page`: how many environments a page has, at most 100. Default: 30, and 100 for `all/3`.
""".
-type list_options() :: #{
    page => pos_integer(),
    per_page => pos_integer()
}.

-doc "Returns the first page of the environments of a project, as `list/3` does.".
-spec list(permitio:client(), Project :: binary()) ->
    {ok, permitio_pages:page(permitio_models:environment_read())} | {error, permitio:error()}.
list(Client, Project) ->
    list(Client, Project, #{}).

-doc """
Returns one page of the environments of a project. The counts of the page are `null`.

The page is empty if there is no such project, and leaves out the environments that the API key may
not read.
""".
-spec list(permitio:client(), Project :: binary(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:environment_read())} | {error, permitio:error()}.
list(Client, Project, Options) ->
    permitio_call:page(Client, list_request(Project, Options)).

-doc "Returns an iterator over all environments of a project, as `all/3` does.".
-spec all(permitio:client(), Project :: binary()) ->
    permitio_pages:iterator(permitio_models:environment_read()).
all(Client, Project) ->
    all(Client, Project, #{}).

-doc """
Returns an iterator over all environments of a project, from the page that the options name. Read it
with `m:permitio_pages`.

There are none if there is no such project, and those that the API key may not read are left out. A
wrong option is an error of the first page.
""".
-spec all(permitio:client(), Project :: binary(), list_options()) ->
    permitio_pages:iterator(permitio_models:environment_read()).
all(Client, Project, Options) ->
    permitio_call:all(Client, list_request(Project, Options)).

list_request(Project, Options) ->
    #{
        operation => ~"list_environments",
        method => get,
        path => ~"/v2/projects/{proj_id}/envs",
        args => #{proj_id => Project},
        options => {[], Options},
        reply => {model, environment_read}
    }.

-doc """
Returns an environment. The kind of the error is `not_found` if there is no such environment.
""".
-spec get(permitio:client(), Project :: binary(), Environment :: binary()) ->
    {ok, permitio_models:environment_read()} | {error, permitio:error()}.
get(Client, Project, Environment) ->
    permitio_call:run(Client, #{
        operation => ~"get_environment",
        method => get,
        path => ~"/v2/projects/{proj_id}/envs/{env_id}",
        args => #{proj_id => Project, env_id => Environment},
        reply => {model, environment_read}
    }).

-doc """
Creates an environment in a project, and returns it.

The kind of the error is:

- `conflict` if the project already has an environment with this key.
- `forbidden` if the API key may not create environments in the project.
- `not_found` if there is no such project.
""".
-spec create(permitio:client(), Project :: binary(), permitio_models:environment_create()) ->
    {ok, permitio_models:environment_read()} | {error, permitio:error()}.
create(Client, Project, Environment) ->
    permitio_call:run(Client, #{
        operation => ~"create_environment",
        method => post,
        path => ~"/v2/projects/{proj_id}/envs",
        args => #{proj_id => Project},
        body => {{model, environment_create}, ~"environment", Environment},
        reply => {model, environment_read}
    }).

-doc """
Changes an environment, and returns the environment after the change.

What the map leaves out stays as it is, and `null` clears a field. The kind of the error is:

- `forbidden` if the API key may not change the environment, or if a policy guard protects it.
- `not_found` if there is no such environment.
""".
-spec update(
    permitio:client(),
    Project :: binary(),
    Environment :: binary(),
    permitio_models:environment_update()
) -> {ok, permitio_models:environment_read()} | {error, permitio:error()}.
update(Client, Project, Environment, Changes) ->
    permitio_call:run(Client, #{
        operation => ~"update_environment",
        method => patch,
        path => ~"/v2/projects/{proj_id}/envs/{env_id}",
        args => #{proj_id => Project, env_id => Environment},
        body => {{model, environment_update}, ~"changes", Changes},
        reply => {model, environment_read}
    }).

-doc """
Deletes an environment with all its data.

The kind of the error is:

- `forbidden` if the API key may not delete the environment, or if a policy guard protects it.
- `not_found` if there is no such environment. If the call was sent again after a failure, an
  environment that is gone by then counts as deleted.
""".
-spec delete(permitio:client(), Project :: binary(), Environment :: binary()) ->
    ok | {error, permitio:error()}.
delete(Client, Project, Environment) ->
    permitio_call:run(Client, #{
        operation => ~"delete_environment",
        method => delete,
        path => ~"/v2/projects/{proj_id}/envs/{env_id}",
        args => #{proj_id => Project, env_id => Environment}
    }).

-doc """
Returns an environment with its statistics, such as the number of users, and with its PDPs.

The PDPs come without their API keys. `permitio_api_keys:get_environment_key/3` returns the key of
the environment. The kind of the error is:

- `forbidden` if the API key may not change the environment. Reading the statistics needs this
  permission too.
- `not_found` if there is no such environment.
""".
-spec stats(permitio:client(), Project :: binary(), Environment :: binary()) ->
    {ok, permitio_models:environment_with_statistics()} | {error, permitio:error()}.
stats(Client, Project, Environment) ->
    permitio_call:run(Client, #{
        operation => ~"stats_environments",
        method => get,
        path => ~"/v2/projects/{proj_id}/envs/{env_id}/stats",
        args => #{proj_id => Project, env_id => Environment},
        reply => {model, environment_with_statistics}
    }).

-doc """
Copies an environment into a new or an existing environment of the same project, and waits for the
end of the copy. Returns the environment that was copied into.

A copy can take longer than the time limit of the call. The kind of the error is then `timeout`, and
the copy may still end. `start_copy/4` does not have this limit.

It copies the policy: resources, roles, condition sets and their rules, relations and role
derivations. Without a `scope` it copies all of them. It does not copy users, tenants or role
assignments.

The default `conflict_strategy`, `~"fail"`, changes nothing if it finds a conflict. It does not copy
custom policy files into an existing environment. A role that both environments have is not a
conflict by itself. It gets the name and the description of the source, and each permission that
only the source has, so its users in the target can do more than before. It is a conflict if its
attributes have other values, or if it would lose a permission.

A copy into an existing environment with the `conflict_strategy` `~"overwrite"` cannot be undone:

- Objects with the same key get the values of the source.
- In the resources that it copies, it deletes what only the target has: attributes, actions with the
  permissions and rules on them, and relations between these resources with their relationship
  tuples and role derivations. A built-in resource such as `__user` keeps its own, unless the
  `scope` names it.
- Of the roles that it copies, it deletes each permission on these resources that the source does
  not have, also if both environments have the action. The same is true for each rule between two
  condition sets that it copies.
- Resources and roles that only the target has stay. So do condition sets, unless
  `delete_target_only_condition_sets` is `true`, which works with both strategies.

The kind of the error is:

- `conflict` if the strategy is `~"fail"` and the target has a resource, a relation or a condition
  set of the copy, or a role that is a conflict, or for another conflict that the message names.
- `forbidden` if the API key may not copy, or if a policy guard protects an object that the copy
  would change.
- `not_found` if one of the environments does not exist.
""".
-spec copy(
    permitio:client(),
    Project :: binary(),
    Environment :: binary(),
    permitio_models:environment_copy()
) -> {ok, permitio_models:environment_read()} | {error, permitio:error()}.
copy(Client, Project, Environment, Copy) ->
    permitio_call:run(Client, #{
        operation => ~"copy_environment",
        method => post,
        path => ~"/v2/projects/{proj_id}/envs/{env_id}/copy",
        args => #{proj_id => Project, env_id => Environment},
        body => {{model, environment_copy}, ~"copy", Copy},
        reply => {model, environment_read}
    }).

-doc "Starts a copy and does not wait for its end, as `start_copy/5` does without options.".
-spec start_copy(
    permitio:client(),
    Project :: binary(),
    Environment :: binary(),
    permitio_models:environment_copy()
) -> {ok, permitio_models:task_result_environment_read()} | {error, permitio:error()}.
start_copy(Client, Project, Environment, Copy) ->
    start_copy(Client, Project, Environment, Copy, #{}).

-doc """
Starts a copy as `copy/4` does, which says what an existing target loses. Returns the task, whose
status is `~"processing"` until the copy ends. Read it with `get_copy_result/5`:

```erlang
copy(Permit, Copy) ->
    {ok, Task} = permitio_environments:start_copy(Permit, ~"shop", ~"staging", Copy),
    copied(Permit, Task).

copied(Permit, #{status := ~"processing", task_id := TaskId}) ->
    {ok, Task} = permitio_environments:get_copy_result(
        Permit, ~"shop", ~"staging", TaskId, #{wait => 20_000}
    ),
    copied(Permit, Task);
copied(_, #{status := ~"success", result := Environment}) ->
    {ok, Environment};
copied(_, #{error := Error}) ->
    {error, Error}.
```

`wait` is how long the API waits for the end of the copy before it answers, in milliseconds, at most
60000. It is added to the time limit of the call. Default: 0.

A copy that failed is not an error of the call: the task has the status `~"failure"`, and `error`
says why. The kind of the error is `not_found` if one of the environments does not exist.
""".
-spec start_copy(
    permitio:client(),
    Project :: binary(),
    Environment :: binary(),
    permitio_models:environment_copy(),
    #{wait => 0..60_000}
) -> {ok, permitio_models:task_result_environment_read()} | {error, permitio:error()}.
start_copy(Client, Project, Environment, Copy, Options) ->
    permitio_call:run(Client, #{
        operation => ~"copy_environment_async",
        method => post,
        path => ~"/v2/projects/{proj_id}/envs/{env_id}/copy/async",
        args => #{proj_id => Project, env_id => Environment},
        options => {[{wait, wait}], Options},
        body => {{model, environment_copy}, ~"copy", Copy},
        reply => {model, task_result_environment_read}
    }).

-doc "Returns how far a copy is, as `get_copy_result/5` does without options.".
-spec get_copy_result(
    permitio:client(), Project :: binary(), Environment :: binary(), TaskId :: binary()
) -> {ok, permitio_models:task_result_environment_read()} | {error, permitio:error()}.
get_copy_result(Client, Project, Environment, TaskId) ->
    get_copy_result(Client, Project, Environment, TaskId, #{}).

-doc """
Returns how far a copy is. The environment is the one that the copy was started from, and the ID of
the task is the `task_id` that `start_copy/5` returned.

`wait` is how long the API waits for the end of the copy before it answers, in milliseconds, at most
60000. It is added to the time limit of the call. Default: 0.

A copy that failed is not an error of the call: the task has the status `~"failure"`, and `error`
says why. The kind of the error is `not_found` if this environment has no such task. The API keeps a
task for a limited time.
""".
-spec get_copy_result(
    permitio:client(),
    Project :: binary(),
    Environment :: binary(),
    TaskId :: binary(),
    #{wait => 0..60_000}
) -> {ok, permitio_models:task_result_environment_read()} | {error, permitio:error()}.
get_copy_result(Client, Project, Environment, TaskId, Options) ->
    permitio_call:run(Client, #{
        operation => ~"get_copy_environment_async_result",
        method => get,
        path => ~"/v2/projects/{proj_id}/envs/{env_id}/copy/async/{task_id}/result",
        args => #{proj_id => Project, env_id => Environment, task_id => TaskId},
        options => {[{wait, wait}], Options},
        reply => {model, task_result_environment_read}
    }).
