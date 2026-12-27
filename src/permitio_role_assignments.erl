-module(permitio_role_assignments).
-moduledoc """
The role assignments of an environment. An assignment gives a user a role in a tenant, or on one
resource instance.

```erlang
{ok, _} = permitio_role_assignments:assign(my_permit, #{
    user => ~"alice", role => ~"editor", tenant => ~"acme"
}),
OfAlice = permitio_role_assignments:all(my_permit, #{user => ~"alice"}),
{ok, Assignments} = permitio_pages:to_list(OfAlice).
```

The first role in a tenant also makes the user a member of the tenant, and removing the last one
ends the membership.

No print or log shows the email, the names and the attributes in a reply of `list_detailed/2` and
`all_detailed/2`. Call such a value to read it, for example `Email()`, or open all of them with
`permitio:reveal/1`.
""".

-export([list/1, list/2, all/1, all/2]).
-export([list_detailed/1, list_detailed/2, all_detailed/1, all_detailed/2]).
-export([assign/2, unassign/2, bulk_assign/2, bulk_assign/3, bulk_unassign/2]).
-export_type([list_options/0]).

-doc """
The options of `list/2`, `all/2`, `list_detailed/2` and `all_detailed/2`. All can be left out. An
assignment has to match every filter.

- `user`: only the assignments of this user, or of a list of up to 100 users, as their keys or IDs.
- `role`: only the assignments of this role, or of a list of up to 100 roles, as their keys or IDs.
- `tenant`: only the assignments in this tenant, or in a list of up to 100 tenants, as their keys or
  IDs.
- `resource`: only the assignments on instances of this resource, such as `~"document"`, or its ID.
- `resource_instance`: only the assignments on this resource instance, such as `~"document:doc-1"`,
  or its ID. Name at most one tenant with it, because the API looks for the instance only in the
  last one.
- `include_total_count`: only for `list/2`, and the other functions refuse it. Whether to ask for
  the `total_count` of the page, which is `null` without this. `list_detailed/2` always gives it.
  The API marks its parameter for this as deprecated. Default: `false`.
- `page`: the number of the page, from 1. `all/2` and `all_detailed/2` start there. Default: 1.
- `per_page`: how many assignments a page has, at most 1000. Default: 30, and 1000 for `all/2` and
  `all_detailed/2`.
""".
-type list_options() :: #{
    user => binary() | [binary(), ...],
    role => binary() | [binary(), ...],
    tenant => binary() | [binary(), ...],
    resource => binary(),
    resource_instance => binary(),
    include_total_count => boolean(),
    page => pos_integer(),
    per_page => pos_integer()
}.

-define(FILTERS, [
    {user, texts},
    {role, texts},
    {tenant, texts},
    {resource, text},
    {resource_instance, text}
]).

-doc "Returns the first page of the role assignments, as `list/2` does.".
-spec list(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:role_assignment_read())} | {error, permitio:error()}.
list(Client) ->
    list(Client, #{}).

-doc """
Returns one page of the role assignments that the options select.

The kind of the error is `not_found` if there is no such `resource` or `resource_instance`.
""".
-spec list(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:role_assignment_read())} | {error, permitio:error()}.
list(Client, Options) ->
    permitio_call:page(Client, list_request(Options)).

-doc "Returns an iterator over all role assignments. Read it with `m:permitio_pages`.".
-spec all(permitio:client()) -> permitio_pages:iterator(permitio_models:role_assignment_read()).
all(Client) ->
    all(Client, #{}).

-doc """
Returns an iterator over all role assignments that the options select. Read it with
`m:permitio_pages`.

A wrong option is an error of the first page.
""".
-spec all(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:role_assignment_read()).
all(Client, Options) ->
    permitio_call:all(Client, list_request(Options)).

list_request(Options) ->
    #{
        operation => ~"list_role_assignments",
        method => get,
        path => ~"/v2/facts/{proj_id}/{env_id}/role_assignments",
        server => facts,
        options => {?FILTERS ++ [{include_total_count, flag}], Options},
        reply => {model, role_assignment_read},
        max_per_page => 1000
    }.

-doc """
Returns the first page of the role assignments with their details, as `list_detailed/2` does.
""".
-spec list_detailed(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:role_assignment_detailed_read())}
    | {error, permitio:error()}.
list_detailed(Client) ->
    list_detailed(Client, #{}).

-doc """
Returns one page of the role assignments that the options select, with the details of the user, the
role, the tenant and the resource instance of each.

The kind of the error is `not_found` if there is no such `resource` or `resource_instance`.
""".
-spec list_detailed(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:role_assignment_detailed_read())}
    | {error, permitio:error()}.
list_detailed(Client, Options) ->
    permitio_call:page(Client, list_detailed_request(Options)).

-doc """
Returns an iterator over all role assignments with their details, as `all_detailed/2` does.
""".
-spec all_detailed(permitio:client()) ->
    permitio_pages:iterator(permitio_models:role_assignment_detailed_read()).
all_detailed(Client) ->
    all_detailed(Client, #{}).

-doc """
Returns an iterator over all role assignments that the options select, with the details of the user,
the role, the tenant and the resource instance of each. Read it with `m:permitio_pages`.

The API leaves an assignment out of its page if the user or the role no longer exists. A page that
has only such assignments is empty and ends the iterator, although others can follow. This is most
likely with small pages, so keep the default of 1000, or use `all/2`, which has these assignments
too.

A wrong option is an error of the first page.
""".
-spec all_detailed(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:role_assignment_detailed_read()).
all_detailed(Client, Options) ->
    permitio_call:all(Client, list_detailed_request(Options)).

list_detailed_request(Options) ->
    #{
        operation => ~"list_role_assignments_detailed",
        method => get,
        path => ~"/v2/facts/{proj_id}/{env_id}/role_assignments/detailed",
        server => facts,
        options => {?FILTERS, Options},
        reply => {model, role_assignment_detailed_read},
        max_per_page => 1000
    }.

-doc """
Assigns a role to a user. Returns the assignment, also if it exists already.

The map needs a tenant, a resource instance or both. With both, a resource instance that does not
exist is created in the tenant, unless it is given by its ID.

The kind of the error is:

- `conflict` if the resource instance is in another tenant, or if another call for the same
  assignment runs at the same moment.
- `not_found` if there is no such user, role, tenant or resource instance.

This call can wait for the PDP: see `permitio:wait_for_sync/2`.
""".
-spec assign(permitio:client(), permitio_models:role_assignment_create()) ->
    {ok, permitio_models:role_assignment_read()} | {error, permitio:error()}.
assign(Client, Assignment) ->
    permitio_call:run(Client, #{
        operation => ~"assign_role",
        method => post,
        path => ~"/v2/facts/{proj_id}/{env_id}/role_assignments",
        server => facts,
        waits => true,
        %% The API refuses the same membership of a tenant the second time.
        resend => {if_failed, {~"role", ~"__role_tenant_association", if_refused}},
        body => {{model, role_assignment_create}, ~"assignment", Assignment},
        reply => {model, role_assignment_read}
    }).

-doc """
Removes a role from a user.

The kind of the error is `not_found` if the user does not have this role there. An earlier attempt
of the same call may have removed it, so `not_found` can mean that too.

This call can wait for the PDP: see `permitio:wait_for_sync/2`.
""".
-spec unassign(permitio:client(), permitio_models:role_assignment_remove()) ->
    ok | {error, permitio:error()}.
unassign(Client, Assignment) ->
    permitio_call:run(Client, #{
        operation => ~"unassign_role",
        method => delete,
        path => ~"/v2/facts/{proj_id}/{env_id}/role_assignments",
        server => facts,
        waits => true,
        body => {{model, role_assignment_remove}, ~"assignment", Assignment}
    }).

-doc """
Assigns roles to users, as `bulk_assign/3` does. If a user does not exist, it assigns nothing and
returns an error of the kind `not_found`.
""".
-spec bulk_assign(permitio:client(), [permitio_models:role_assignment_create()]) ->
    {ok, permitio_models:bulk_role_assignment_report()} | {error, permitio:error()}.
bulk_assign(Client, Assignments) ->
    bulk_assign(Client, Assignments, #{}).

-doc """
Assigns roles to users, at least one, as `assign/2` does. Returns how many assignments are new. If
the API answers with an error, it assigned nothing. The API limits how many one call takes, see
[bulk limits](https://docs.permit.io/how-to/bulk-operations#bulk-limits).

An assignment on a resource instance that does not exist needs the key of a tenant, because the API
does not take an ID here.

`missing_users` says what happens to an assignment whose user does not exist. Default: `~"fail"`.

- `~"fail"`: the call assigns nothing and returns an error.
- `~"ignore"`: the assignment is skipped, and the call succeeds. Compare the count with the number
  of assignments. It does not say which ones were skipped, and does not tell them from those that
  existed already. The API still creates the resource instances of skipped assignments, if they do
  not exist.
- `~"create"`: the user is created.

After a server error or a lost reply the client sends the request again. The count is that of the
last request, and leaves out what an earlier one assigned.

The kind of the error is:

- `conflict` if a resource instance is in another tenant.
- `forbidden` if there are more assignments than the API allows in one call, or if the API key may
  not assign roles.
- `not_found` if there is no such role or tenant, no resource instance with the given ID, or, with
  `~"fail"`, no such user.
""".
-spec bulk_assign(permitio:client(), [permitio_models:role_assignment_create()], #{
    missing_users => permitio_models:missing_user_policy()
}) ->
    {ok, permitio_models:bulk_role_assignment_report()} | {error, permitio:error()}.
bulk_assign(Client, Assignments, Options) ->
    permitio_call:run(Client, #{
        operation => ~"bulk_assign_role",
        method => post,
        path => ~"/v2/facts/{proj_id}/{env_id}/role_assignments/bulk",
        server => facts,
        resend => if_failed,
        options => {[{missing_users, {always, ~"missing_user_policy", ~"fail"}}], Options},
        body => {{list, {model, role_assignment_create}}, ~"assignments", Assignments},
        reply => {model, bulk_role_assignment_report}
    }).

-doc """
Removes roles from users, at least one. Returns how many assignments were removed. The API limits
how many one call takes, see
[bulk limits](https://docs.permit.io/how-to/bulk-operations#bulk-limits).

Assignments that do not exist are skipped, and the call still succeeds. Compare the count with the
number of assignments. It does not say which ones were skipped.

An assignment on a resource instance is skipped only if the instance exists. Deleting an instance
also removes the roles on it, so leave out assignments on deleted instances.

After a server error or a lost reply the client sends the request again. The count then leaves out
what an earlier request removed.

The kind of the error is:

- `forbidden` if there are more assignments than the API allows in one call, or if the API key may
  not remove roles.
- `not_found` if a resource instance does not exist in the tenant of its assignment. The call then
  removes nothing.
""".
-spec bulk_unassign(permitio:client(), [permitio_models:role_assignment_remove()]) ->
    {ok, permitio_models:bulk_role_unassignment_report()} | {error, permitio:error()}.
bulk_unassign(Client, Assignments) ->
    permitio_call:run(Client, #{
        operation => ~"bulk_unassign_role",
        method => delete,
        path => ~"/v2/facts/{proj_id}/{env_id}/role_assignments/bulk",
        server => facts,
        body => {{list, {model, role_assignment_remove}}, ~"assignments", Assignments},
        reply => {model, bulk_role_unassignment_report}
    }).
