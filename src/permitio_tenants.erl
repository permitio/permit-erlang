-module(permitio_tenants).
-moduledoc """
The tenants of an environment, and the users that belong to them.

```erlang
{ok, _} = permitio_tenants:create(my_permit, #{
    key => ~"acme", name => ~"Acme Inc", attributes => #{tier => ~"gold"}
}),
{ok, _} = permitio_tenants:add_user(my_permit, ~"acme", #{key => ~"alice"}).
```

A function takes the key or the ID of a tenant or a user.

No print or log shows the attributes of a tenant in a reply, nor the email, the names and the
attributes of a user. Call such a value to read it, for example `Attributes()`, or open all of them
with `permitio:reveal/1`.
""".

-export([list/1, list/2, all/1, all/2, get/2, create/2, update/3, delete/2]).
-export([list_tenant_users/2, list_tenant_users/3, all_tenant_users/2, all_tenant_users/3]).
-export([add_user/3, remove_user/3, bulk_create/2, bulk_delete/2]).
-export_type([list_options/0, list_tenant_users_options/0]).

-doc """
The options of `list/2` and `all/2`. All can be left out.

- `search`: only tenants whose key or name has this text.
- `attributes`: only tenants that have all these values, such as `#{tier => ~"gold"}`. A value is a
  text, a number or a boolean. The API compares the text of the values, with the same case. So
  `true` also finds the text `~"true"`, and `10` does not find a value that was saved as `10.0`.
- `include_total_count`: whether the page has a `total_count`, which is `null` without this. The API
  marks this parameter as deprecated. Only for `list/2`: `all/2` refuses it. Default: `false`.
- `page`: the number of the page, from 1. `all/2` starts there. Default: 1.
- `per_page`: how many tenants a page has, at most 100. Default: 30, and 100 for `all/2`.
""".
-type list_options() :: #{
    search => binary(),
    attributes => #{atom() | binary() => binary() | number() | boolean()},
    include_total_count => boolean(),
    page => pos_integer(),
    per_page => pos_integer()
}.

-doc """
The options of `list_tenant_users/3` and `all_tenant_users/3`. All can be left out.

- `search`: only users whose key, email, first name or last name has this text, in upper or lower
  case.
- `role`: only users who have this role in the tenant, as its key or ID. Roles on resource instances
  do not count. An empty text finds the users of the tenant who have no role at all, also none in
  another tenant or on a resource instance.
- `include_resource_instance_roles`: whether the `associated_tenants` of each user also have the
  roles on resource instances. Default: `false`.
- `page`: the number of the page, from 1. `all_tenant_users/3` starts there. Default: 1.
- `per_page`: how many users a page has, at most 100. Default: 30, and 100 for
  `all_tenant_users/3`.
""".
-type list_tenant_users_options() :: #{
    search => binary(),
    role => binary(),
    include_resource_instance_roles => boolean(),
    page => pos_integer(),
    per_page => pos_integer()
}.

-define(FILTERS, [
    {search, text},
    {attributes, attributes},
    {include_total_count, flag}
]).
-define(USER_FILTERS, [
    {search, text},
    {role, any_text},
    {include_resource_instance_roles, flag}
]).

-doc "Returns the first page of the tenants, as `list/2` does.".
-spec list(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:tenant_read())} | {error, permitio:error()}.
list(Client) ->
    list(Client, #{}).

-doc "Returns one page of the tenants that the options select.".
-spec list(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:tenant_read())} | {error, permitio:error()}.
list(Client, Options) ->
    permitio_call:page(Client, list_request(Options)).

-doc "Returns an iterator over all tenants. Read it with `m:permitio_pages`.".
-spec all(permitio:client()) -> permitio_pages:iterator(permitio_models:tenant_read()).
all(Client) ->
    all(Client, #{}).

-doc """
Returns an iterator over all tenants that the options select. Read it with `m:permitio_pages`.

A wrong option is an error of the first page.
""".
-spec all(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:tenant_read()).
all(Client, Options) ->
    permitio_call:all(Client, list_request(Options)).

list_request(Options) ->
    #{
        operation => ~"list_tenants",
        method => get,
        path => ~"/v2/facts/{proj_id}/{env_id}/tenants",
        server => facts,
        options => {?FILTERS, Options},
        reply => {model, tenant_read}
    }.

-doc "Returns a tenant. The kind of the error is `not_found` if there is no such tenant.".
-spec get(permitio:client(), Tenant :: binary()) ->
    {ok, permitio_models:tenant_read()} | {error, permitio:error()}.
get(Client, Tenant) ->
    permitio_call:run(Client, #{
        operation => ~"get_tenant",
        method => get,
        path => ~"/v2/facts/{proj_id}/{env_id}/tenants/{tenant_id}",
        server => facts,
        args => #{tenant_id => Tenant},
        reply => {model, tenant_read}
    }).

-doc """
Creates a tenant, and returns it as the API stored it.

The kind of the error is `conflict` if there is already a tenant with this key, even an identical
one.

This call can wait for the PDP: see `permitio:wait_for_sync/2`.
""".
-spec create(permitio:client(), permitio_models:tenant_create()) ->
    {ok, permitio_models:tenant_read()} | {error, permitio:error()}.
create(Client, Tenant) ->
    permitio_call:run(Client, #{
        operation => ~"create_tenant",
        method => post,
        path => ~"/v2/facts/{proj_id}/{env_id}/tenants",
        server => facts,
        waits => true,
        body => {{model, tenant_create}, ~"tenant", Tenant},
        reply => {model, tenant_read}
    }).

-doc """
Changes a tenant, and returns the tenant after the change.

What the map leaves out stays as it is, and `null` clears a field. New attributes replace all old
ones. The kind of the error is `not_found` if there is no such tenant.
""".
-spec update(permitio:client(), Tenant :: binary(), permitio_models:tenant_update()) ->
    {ok, permitio_models:tenant_read()} | {error, permitio:error()}.
update(Client, Tenant, Update) ->
    permitio_call:run(Client, #{
        operation => ~"update_tenant",
        method => patch,
        path => ~"/v2/facts/{proj_id}/{env_id}/tenants/{tenant_id}",
        server => facts,
        args => #{tenant_id => Tenant},
        body => {{model, tenant_update}, ~"update", Update},
        reply => {model, tenant_read}
    }).

-doc """
Deletes a tenant with all data that belongs to it.

The kind of the error is `not_found` if there is no such tenant. If the call was sent again after a
failure, a tenant that is gone by then counts as deleted.
""".
-spec delete(permitio:client(), Tenant :: binary()) -> ok | {error, permitio:error()}.
delete(Client, Tenant) ->
    permitio_call:run(Client, #{
        operation => ~"delete_tenant",
        method => delete,
        path => ~"/v2/facts/{proj_id}/{env_id}/tenants/{tenant_id}",
        server => facts,
        args => #{tenant_id => Tenant}
    }).

-doc "Returns the first page of the users of a tenant, as `list_tenant_users/3` does.".
-spec list_tenant_users(permitio:client(), Tenant :: binary()) ->
    {ok, permitio_pages:page(permitio_models:user_read())} | {error, permitio:error()}.
list_tenant_users(Client, Tenant) ->
    list_tenant_users(Client, Tenant, #{}).

-doc """
Returns one page of the users of a tenant that the options select. The page has no users if there is
no such tenant.
""".
-spec list_tenant_users(permitio:client(), Tenant :: binary(), list_tenant_users_options()) ->
    {ok, permitio_pages:page(permitio_models:user_read())} | {error, permitio:error()}.
list_tenant_users(Client, Tenant, Options) ->
    permitio_call:page(Client, list_tenant_users_request(Tenant, Options)).

-doc "Returns an iterator over all users of a tenant, as `all_tenant_users/3` does.".
-spec all_tenant_users(permitio:client(), Tenant :: binary()) ->
    permitio_pages:iterator(permitio_models:user_read()).
all_tenant_users(Client, Tenant) ->
    all_tenant_users(Client, Tenant, #{}).

-doc """
Returns an iterator over all users of a tenant that the options select. Read it with
`m:permitio_pages`.

There are none if there is no such tenant. A wrong tenant key or option is an error of the first
page.
""".
-spec all_tenant_users(permitio:client(), Tenant :: binary(), list_tenant_users_options()) ->
    permitio_pages:iterator(permitio_models:user_read()).
all_tenant_users(Client, Tenant, Options) ->
    permitio_call:all(Client, list_tenant_users_request(Tenant, Options)).

list_tenant_users_request(Tenant, Options) ->
    #{
        operation => ~"list_tenant_users",
        method => get,
        path => ~"/v2/facts/{proj_id}/{env_id}/tenants/{tenant_id}/users",
        server => facts,
        args => #{tenant_id => Tenant},
        options => {?USER_FILTERS, Options},
        reply => {model, user_read}
    }.

-doc """
Creates a user and adds it to a tenant. Returns the user as the API stored it.

A role assignment of the user applies in the tenant that it names, which can be another one, and
adds the user to that tenant too. To add a user that exists already, assign it a role in the tenant
with `permitio_users:assign_role/3`.

The kind of the error is:

- `conflict` if the environment already has a user with this key, in this tenant or not, or if a
  role assignment names a resource instance that is in another tenant.
- `not_found` if there is no such tenant, or if a role assignment names a role, a tenant or a
  resource that does not exist.
""".
-spec add_user(permitio:client(), Tenant :: binary(), permitio_models:user_create()) ->
    {ok, permitio_models:user_read()} | {error, permitio:error()}.
add_user(Client, Tenant, User) ->
    permitio_call:run(Client, #{
        operation => ~"add_user_to_tenant",
        method => post,
        path => ~"/v2/facts/{proj_id}/{env_id}/tenants/{tenant_id}/users",
        server => facts,
        args => #{tenant_id => Tenant},
        body => {{model, user_create}, ~"user", User},
        reply => {model, user_read}
    }).

-doc """
Removes a user from a tenant, with the roles that the user has in it, also on its resource
instances. A user who then has no role or membership in any tenant is deleted from the environment.

The kind of the error is `not_found` if the user has neither a role nor a membership in the tenant.
If the call was sent again after a failure, a user who has none by then counts as removed.
""".
-spec remove_user(permitio:client(), Tenant :: binary(), User :: binary()) ->
    ok | {error, permitio:error()}.
remove_user(Client, Tenant, User) ->
    permitio_call:run(Client, #{
        operation => ~"delete_tenant_user",
        method => delete,
        path => ~"/v2/facts/{proj_id}/{env_id}/tenants/{tenant_id}/users/{user_id}",
        server => facts,
        args => #{tenant_id => Tenant, user_id => User}
    }).

-doc """
Creates tenants, at least one, as `create/2` does. If the API answers with an error, it created none
of them. The API limits how many one call takes, see
[bulk limits](https://docs.permit.io/how-to/bulk-operations#bulk-limits).

The kind of the error is:

- `conflict` if there is already a tenant with one of the keys.
- `forbidden` if there are more tenants than the API allows in one call, or if the API key may not
  create tenants.
""".
-spec bulk_create(permitio:client(), [permitio_models:tenant_create()]) ->
    ok | {error, permitio:error()}.
bulk_create(Client, Tenants) ->
    permitio_call:run(Client, #{
        operation => ~"bulk_create_tenants",
        method => post,
        path => ~"/v2/facts/{proj_id}/{env_id}/bulk/tenants",
        server => facts,
        field => ~"operations",
        body => {{list, {model, tenant_create}}, ~"tenants", Tenants}
    }).

-doc """
Deletes tenants with all data that belongs to them. The list has their keys or IDs, at least one,
and each tenant once. The API limits how many one call takes, see
[bulk limits](https://docs.permit.io/how-to/bulk-operations#bulk-limits).

If one of them does not exist, the call fails and deletes none, unlike
`permitio_users:bulk_delete/2`. The client sends the request again after a server error or a lost
reply. The call can then fail with the kind `not_found` although an earlier request deleted the
tenants.

The kind of the error is:

- `forbidden` if there are more tenants than the API allows in one call, or if the API key may not
  delete tenants.
- `not_found` if one of the tenants does not exist.
""".
-spec bulk_delete(permitio:client(), Tenants :: [binary()]) -> ok | {error, permitio:error()}.
bulk_delete(Client, Tenants) ->
    permitio_call:run(Client, #{
        operation => ~"bulk_delete_tenants",
        method => delete,
        path => ~"/v2/facts/{proj_id}/{env_id}/bulk/tenants",
        server => facts,
        field => ~"idents",
        body => {{list, string}, ~"tenants", Tenants}
    }).
