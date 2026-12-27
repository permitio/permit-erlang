-module(permitio_users).
-moduledoc """
The users of an environment, and their roles.

```erlang
{ok, _} = permitio_users:sync(my_permit, #{
    key => ~"alice", email => ~"alice@example.com", attributes => #{department => ~"finance"}
}),
{ok, _} = permitio_users:assign_role(my_permit, ~"alice", #{role => ~"editor", tenant => ~"acme"}).
```

A function for one user takes the key or the ID of the user. To list or change the roles of several
users, use `m:permitio_role_assignments`.

No print or log shows the email, the names and the attributes of a user in a reply. Call such a
value to read it, for example `Email()`, or open all of them with `permitio:reveal/1`.
""".

-export([list/1, list/2, all/1, all/2, get/2, create/2, update/3, sync/2, delete/2]).
-export([assign_role/3, unassign_role/3, get_assigned_roles/2, get_assigned_roles/3]).
-export([bulk_create/2, bulk_replace/2, bulk_delete/2]).
-export_type([list_options/0]).

-doc """
The options of `list/2` and `all/2`. All can be left out.

- `search`: only users whose key, email, first name or last name has this text, in upper or lower
  case.
- `search_operator`: where the text of `search` has to be: `~"contains"`, `~"startswith"` or
  `~"endswith"`. Default: `~"contains"`.
- `role`: only users who have this role in a tenant, as its key or ID. Roles on resource instances
  do not count. An empty text finds the users who have no role at all, also none on a resource
  instance.
- `include_resource_instance_roles`: whether the `associated_tenants` of each user also have the
  roles on resource instances. Default: `false`.
- `page`: the number of the page, from 1. `all/2` starts there. Default: 1.
- `per_page`: how many users a page has, at most 100. Default: 30, and 100 for `all/2`.
""".
-type list_options() :: #{
    search => binary(),
    search_operator => permitio_models:search_operator(),
    role => binary(),
    include_resource_instance_roles => boolean(),
    page => pos_integer(),
    per_page => pos_integer()
}.

-define(FILTERS, [
    {search, text},
    {search_operator, text},
    {role, any_text},
    {include_resource_instance_roles, flag}
]).

-doc "Returns the first page of the users, as `list/2` does.".
-spec list(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:user_read())} | {error, permitio:error()}.
list(Client) ->
    list(Client, #{}).

-doc """
Returns one page of the users that the options select.

```erlang
{ok, #{items := Users, total_count := Total}} =
    permitio_users:list(my_permit, #{search => ~"alice", page => 1, per_page => 50}).
```

To read all pages, use `all/2`.
""".
-spec list(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:user_read())} | {error, permitio:error()}.
list(Client, Options) ->
    permitio_call:page(Client, list_request(Options)).

-doc "Returns an iterator over all users. Read it with `m:permitio_pages`.".
-spec all(permitio:client()) -> permitio_pages:iterator(permitio_models:user_read()).
all(Client) ->
    all(Client, #{}).

-doc """
Returns an iterator over all users that the options select. Read it with `m:permitio_pages`.

```erlang
Editors = permitio_users:all(my_permit, #{role => ~"editor"}),
{ok, Users} = permitio_pages:to_list(Editors).
```

A wrong option is an error of the first page.
""".
-spec all(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:user_read()).
all(Client, Options) ->
    permitio_call:all(Client, list_request(Options)).

list_request(Options) ->
    #{
        operation => ~"list_users",
        method => get,
        path => ~"/v2/facts/{proj_id}/{env_id}/users",
        server => facts,
        options => {?FILTERS, Options},
        reply => {model, user_read}
    }.

-doc "Returns a user. The kind of the error is `not_found` if there is no such user.".
-spec get(permitio:client(), User :: binary()) ->
    {ok, permitio_models:user_read()} | {error, permitio:error()}.
get(Client, User) ->
    permitio_call:run(Client, #{
        operation => ~"get_user",
        method => get,
        path => ~"/v2/facts/{proj_id}/{env_id}/users/{user_id}",
        server => facts,
        args => #{user_id => User},
        reply => {model, user_read}
    }).

-doc """
Creates a user, with the role assignments that it names. Returns the user as the API stored it.

The kind of the error is:

- `conflict` if there is already a user with this key, or if a role assignment names a resource
  instance that is in another tenant.
- `not_found` if a role assignment names a role, a tenant or a resource that does not exist.

This call can wait for the PDP: see `permitio:wait_for_sync/2`. The wait is for the user. A role can
reach the PDP later, such as one on a resource instance. To wait for a role, use `assign_role/3`.
""".
-spec create(permitio:client(), permitio_models:user_create()) ->
    {ok, permitio_models:user_read()} | {error, permitio:error()}.
create(Client, User) ->
    permitio_call:run(Client, #{
        operation => ~"create_user",
        method => post,
        path => ~"/v2/facts/{proj_id}/{env_id}/users",
        server => facts,
        waits => true,
        body => {{model, user_create}, ~"user", User},
        reply => {model, user_read}
    }).

-doc """
Changes a user, and returns the user after the change.

What the map leaves out stays as it is, and `null` clears a field. New attributes replace all old
ones. The kind of the error is `not_found` if there is no such user.

This call can wait for the PDP: see `permitio:wait_for_sync/2`.
""".
-spec update(permitio:client(), User :: binary(), permitio_models:user_update()) ->
    {ok, permitio_models:user_read()} | {error, permitio:error()}.
update(Client, User, Update) ->
    permitio_call:run(Client, #{
        operation => ~"update_user",
        method => patch,
        path => ~"/v2/facts/{proj_id}/{env_id}/users/{user_id}",
        server => facts,
        waits => true,
        args => #{user_id => User},
        body => {{model, user_update}, ~"update", Update},
        reply => {model, user_read}
    }).

-doc """
Creates a user, or updates the one with the same key. Use it when a user logs in, for example.

```erlang
{ok, #{user := User, created := IsNew}} = permitio_users:sync(my_permit, #{
    key => ~"alice",
    email => ~"alice@example.com",
    attributes => #{department => ~"finance"},
    role_assignments => [#{role => ~"viewer", tenant => ~"acme"}]
}).
```

What the map leaves out of a user that exists stays as it is, and new attributes replace all old
ones. The role assignments are added to those that the user has. To remove one, use
`unassign_role/3`.

It returns the user after the change, and in `created` whether the user is new. After a lost reply
or a conflict, `created` can be `false` although this call created the user.

The kind of the error is:

- `conflict` if a role assignment names a resource instance that is in another tenant.
- `not_found` if a role assignment names a role, a tenant or a resource that does not exist.

This call can wait for the PDP: see `permitio:wait_for_sync/2`. The wait is for the user. A role can
reach the PDP later, such as one on a resource instance. To wait for a role, use `assign_role/3`.
""".
-spec sync(permitio:client(), permitio_models:user_create()) ->
    {ok, #{user := permitio_models:user_read(), created := boolean()}} | {error, permitio:error()}.
sync(Client, User) ->
    permitio_call:run(Client, #{
        operation => ~"replace_user",
        method => put,
        path => ~"/v2/facts/{proj_id}/{env_id}/users/{user_id}",
        server => facts,
        waits => true,
        resend => if_failed_or_conflict,
        args => #{user_id => key(User)},
        body => {{model, user_create}, ~"user", User},
        reply => fun(Json, Status) ->
            #{
                user => permitio_codec:from_json({model, user_read}, Json, ~""),
                created => Status =:= 201
            }
        end
    }).

%% The body is checked first, so a user without a key never reaches the path.
key(#{key := Key}) -> Key;
key(_) -> ~"".

-doc """
Deletes a user with everything that belongs to it, such as its role assignments.

The kind of the error is `not_found` if there is no such user. If the call was sent again after a
failure, a user who is gone by then counts as deleted.
""".
-spec delete(permitio:client(), User :: binary()) -> ok | {error, permitio:error()}.
delete(Client, User) ->
    permitio_call:run(Client, #{
        operation => ~"delete_user",
        method => delete,
        path => ~"/v2/facts/{proj_id}/{env_id}/users/{user_id}",
        server => facts,
        args => #{user_id => User}
    }).

-doc """
Assigns a role to a user. Returns the assignment, also if it exists already.

```erlang
InTenant = #{role => ~"viewer", tenant => ~"acme"},
{ok, _} = permitio_users:assign_role(my_permit, ~"alice", InTenant),
OnReport = #{role => ~"editor", resource_instance => ~"document:report-7"},
{ok, _} = permitio_users:assign_role(my_permit, ~"alice", OnReport).
```

The map needs a tenant, a resource instance or both. With both, a resource instance that does not
exist is created in the tenant, unless it is given by its ID.

The kind of the error is:

- `conflict` if the resource instance is in another tenant, or if another call for the same
  assignment runs at the same moment.
- `not_found` if there is no such user, role, tenant or resource instance.

This call can wait for the PDP: see `permitio:wait_for_sync/2`.
""".
-spec assign_role(permitio:client(), User :: binary(), permitio_models:user_role_create()) ->
    {ok, permitio_models:role_assignment_read()} | {error, permitio:error()}.
assign_role(Client, User, Role) ->
    permitio_call:run(Client, #{
        operation => ~"assign_role_to_user",
        method => post,
        path => ~"/v2/facts/{proj_id}/{env_id}/users/{user_id}/roles",
        server => facts,
        waits => true,
        %% The API refuses the same membership of a tenant the second time.
        resend => {if_failed, {~"role", ~"__role_tenant_association", if_refused}},
        args => #{user_id => User},
        body => {{model, user_role_create}, ~"role", Role},
        reply => {model, role_assignment_read}
    }).

-doc """
Removes a role from a user.

The kind of the error is `not_found` if the user does not have this role there. An earlier attempt
of the same call may have removed it, so `not_found` can mean that too.

This call can wait for the PDP: see `permitio:wait_for_sync/2`.
""".
-spec unassign_role(permitio:client(), User :: binary(), permitio_models:user_role_remove()) ->
    ok | {error, permitio:error()}.
unassign_role(Client, User, Role) ->
    permitio_call:run(Client, #{
        operation => ~"unassign_role_from_user",
        method => delete,
        path => ~"/v2/facts/{proj_id}/{env_id}/users/{user_id}/roles",
        server => facts,
        waits => true,
        args => #{user_id => User},
        body => {{model, user_role_remove}, ~"role", Role}
    }).

-doc "The role assignments of a user in all tenants, as `get_assigned_roles/3` returns them.".
-spec get_assigned_roles(permitio:client(), User :: binary()) ->
    permitio_pages:iterator(permitio_models:role_assignment_read()).
get_assigned_roles(Client, User) ->
    get_assigned_roles(Client, User, #{}).

-doc """
Returns an iterator over the role assignments of a user, with those on resource instances. Read it
with `m:permitio_pages`.

`tenant`, a key or an ID, selects the assignments in one tenant. There are none if the user or the
tenant does not exist.

It always asks the Permit API, also if the option `facts_via_pdp` of the client is set. To read
them through the PDP, use `permitio_role_assignments:all/2`.
""".
-spec get_assigned_roles(permitio:client(), User :: binary(), #{tenant => binary()}) ->
    permitio_pages:iterator(permitio_models:role_assignment_read()).
get_assigned_roles(Client, User, Options) ->
    permitio_call:all(Client, #{
        operation => ~"list_role_assignments",
        method => get,
        path => ~"/v2/facts/{proj_id}/{env_id}/role_assignments",
        options => {[{user, text}, {tenant, text}], with_user(User, Options)},
        %% The user is an argument, so another one in the options is a mistake.
        check => fun(_) ->
            _ = permitio_codec:to_json(string, User, ~"user"),
            permitio_codec:known([tenant], Options, ~"options")
        end,
        reply => {model, role_assignment_read},
        max_per_page => 1000
    }).

with_user(User, #{} = Options) -> Options#{user => User};
with_user(_, Options) -> Options.

-doc """
Creates users, at least one, as `create/2` does. If the API answers with an error, it created none
of them. The API limits how many one call takes, see
[bulk limits](https://docs.permit.io/how-to/bulk-operations#bulk-limits).

The kind of the error is:

- `conflict` if there is already a user with one of the keys, or if a role assignment names a
  resource instance that is in another tenant.
- `forbidden` if there are more users than the API allows in one call, or if the API key may not
  create users.
- `not_found` if a role assignment names a role, a tenant or a resource that does not exist.
""".
-spec bulk_create(permitio:client(), [permitio_models:user_create()]) ->
    ok | {error, permitio:error()}.
bulk_create(Client, Users) ->
    permitio_call:run(Client, #{
        operation => ~"bulk_create_users",
        method => post,
        path => ~"/v2/facts/{proj_id}/{env_id}/bulk/users",
        server => facts,
        field => ~"operations",
        body => {{list, {model, user_create}}, ~"users", Users}
    }).

-doc """
Creates each user that does not exist, and updates each one that does, as `sync/2` does. The list
has at least one user, and each key once. The API limits how many one call takes, see
[bulk limits](https://docs.permit.io/how-to/bulk-operations#bulk-limits).

What a map leaves out of a user that exists stays as it is, and no role is removed. If the API
answers with an error, it changed nothing.

The kind of the error is:

- `conflict` if a role assignment names a resource instance that is in another tenant.
- `forbidden` if there are more users or role assignments than the API allows in one call, or if the
  API key may not update users.
- `not_found` if a role assignment names a role, a tenant or a resource that does not exist.
""".
-spec bulk_replace(permitio:client(), [permitio_models:user_create()]) ->
    ok | {error, permitio:error()}.
bulk_replace(Client, Users) ->
    permitio_call:run(Client, #{
        operation => ~"bulk_replace_users",
        method => put,
        path => ~"/v2/facts/{proj_id}/{env_id}/bulk/users",
        server => facts,
        field => ~"operations",
        body => {{list, {model, user_create}}, ~"users", Users}
    }).

-doc """
Deletes users, at least one, with everything that belongs to them, such as their role assignments.
The list has their keys or IDs. The API limits how many one call takes, see
[bulk limits](https://docs.permit.io/how-to/bulk-operations#bulk-limits).

Users that do not exist are skipped, and the API does not say which or how many those were. The kind
of the error is `forbidden` if there are more users than the API allows in one call, or if the API
key may not delete users.
""".
-spec bulk_delete(permitio:client(), Users :: [binary()]) -> ok | {error, permitio:error()}.
bulk_delete(Client, Users) ->
    permitio_call:run(Client, #{
        operation => ~"bulk_delete_users",
        method => delete,
        path => ~"/v2/facts/{proj_id}/{env_id}/bulk/users",
        server => facts,
        field => ~"idents",
        body => {{list, string}, ~"users", Users}
    }).
