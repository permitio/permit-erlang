-module(permitio_projects).
-moduledoc """
The projects of the organization that the API key belongs to.

```erlang
{ok, _} = permitio_projects:create(my_permit, #{key => ~"billing", name => ~"Billing"}),
{ok, _} = permitio_projects:update(my_permit, ~"billing", #{description => ~"All invoices"}).
```

A function for one project takes its key or ID. The scope of the client does not matter here.

An API key of the organization works for every project. The key of a project or an environment reads
only its own project, and cannot create one. A change needs a key with write or admin access to the
project.

No print or log shows the settings of a project in a reply. Open them with `permitio:reveal/1`.
""".

-export([list/1, list/2, all/1, all/2, get/2, create/2, update/3, delete/2]).
-export_type([list_options/0]).

-doc """
The options of `list/2` and `all/2`. All can be left out.

- `page`: the number of the page, from 1. `all/2` starts there. Default: 1.
- `per_page`: how many projects a page has, at most 100. Default: 30, and 100 for `all/2`.
""".
-type list_options() :: #{
    page => pos_integer(),
    per_page => pos_integer()
}.

-doc "Returns the first page of the projects, as `list/2` does.".
-spec list(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:project_read())} | {error, permitio:error()}.
list(Client) ->
    list(Client, #{}).

-doc """
Returns one page of the projects that the API key may read. The counts of the page are `null`.
""".
-spec list(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:project_read())} | {error, permitio:error()}.
list(Client, Options) ->
    permitio_call:page(Client, list_request(Options)).

-doc """
Returns an iterator over all projects that the API key may read. Read it with `m:permitio_pages`.
""".
-spec all(permitio:client()) -> permitio_pages:iterator(permitio_models:project_read()).
all(Client) ->
    all(Client, #{}).

-doc """
Returns an iterator over all projects that the API key may read, from the page that the options
name. Read it with `m:permitio_pages`.

A wrong option is an error of the first page.
""".
-spec all(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:project_read()).
all(Client, Options) ->
    permitio_call:all(Client, list_request(Options)).

list_request(Options) ->
    #{
        operation => ~"list_projects",
        method => get,
        path => ~"/v2/projects",
        options => {[], Options},
        reply => {model, project_read}
    }.

-doc "Returns a project. The kind of the error is `not_found` if there is no such project.".
-spec get(permitio:client(), Project :: binary()) ->
    {ok, permitio_models:project_read()} | {error, permitio:error()}.
get(Client, Project) ->
    permitio_call:run(Client, #{
        operation => ~"get_project",
        method => get,
        path => ~"/v2/projects/{proj_id}",
        args => #{proj_id => Project},
        reply => {model, project_read}
    }).

-doc """
Creates a project, and returns it. This needs an API key of the organization.

The kind of the error is:

- `conflict` if there is already a project with this key.
- `forbidden` if the API key may not create projects.
""".
-spec create(permitio:client(), permitio_models:project_create()) ->
    {ok, permitio_models:project_read()} | {error, permitio:error()}.
create(Client, Project) ->
    permitio_call:run(Client, #{
        operation => ~"create_project",
        method => post,
        path => ~"/v2/projects",
        body => {{model, project_create}, ~"project", Project},
        reply => {model, project_read}
    }).

-doc """
Changes a project, and returns the project after the change.

What the map leaves out stays as it is, and `null` clears a field. The kind of the error is
`not_found` if there is no such project.
""".
-spec update(permitio:client(), Project :: binary(), permitio_models:project_update()) ->
    {ok, permitio_models:project_read()} | {error, permitio:error()}.
update(Client, Project, Changes) ->
    permitio_call:run(Client, #{
        operation => ~"update_project",
        method => patch,
        path => ~"/v2/projects/{proj_id}",
        args => #{proj_id => Project},
        body => {{model, project_update}, ~"changes", Changes},
        reply => {model, project_read}
    }).

-doc """
Deletes a project with its environments and all their data.

The kind of the error is:

- `forbidden` if the API key may not delete the project, or if a policy guard protects one of its
  environments.
- `not_found` if there is no such project. If the call was sent again after a failure, a project
  that is gone by then counts as deleted.
""".
-spec delete(permitio:client(), Project :: binary()) -> ok | {error, permitio:error()}.
delete(Client, Project) ->
    permitio_call:run(Client, #{
        operation => ~"delete_project",
        method => delete,
        path => ~"/v2/projects/{proj_id}",
        args => #{proj_id => Project}
    }).
