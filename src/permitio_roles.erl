-module(permitio_roles).
-moduledoc """
The tenant roles of an environment, and their permissions. A user has such a role in a tenant, and
it can grant permissions on every resource.

```erlang
{ok, _} = permitio_roles:create(my_permit, #{
    key => ~"auditor", name => ~"Auditor", permissions => [~"document:read"]
}),
{ok, _} = permitio_roles:assign_permissions(my_permit, ~"auditor", [~"folder:read"]).
```

A function for one role takes the key or the ID of the role. For the roles of one resource, use
`m:permitio_resource_roles`. To give a role to a user, use `permitio_users:assign_role/3`.

No print or log shows the attributes of a role in a reply. Call the value to read it, for example
`Attributes()`, or open the whole reply with `permitio:reveal/1`.
""".

-export([list/1, list/2, all/1, all/2, get/2, create/2, update/3, delete/2]).
-export([ancestors/2, descendants/2, assign_permissions/3, remove_permissions/3]).
-export([bulk_replace/2]).
-export_type([list_options/0]).

-doc """
The options of `list/2` and `all/2`. All can be left out.

- `attributes`: only roles that have these values of their attributes, such as
  `#{tier => ~"gold"}`. A role has to match all of them. The API compares the text of the values,
  with the same case. So `true` also finds the text `~"true"`, and `10` does not find a value that
  was saved as `10.0`.
- `include_total_count`: whether to ask for the `total_count` of the page, which is `null` without
  this. The API marks its parameter for this as deprecated, and `all/2` refuses the option. Default:
  `false`.
- `search`: only roles whose name or key has this text.
- `page`: the number of the page, from 1. `all/2` starts there. Default: 1.
- `per_page`: how many roles a page has, at most 100. Default: 30, and 100 for `all/2`.
""".
-type list_options() :: #{
    attributes => #{atom() | binary() => binary() | number() | boolean()},
    include_total_count => boolean(),
    search => binary(),
    page => pos_integer(),
    per_page => pos_integer()
}.

-define(FILTERS, [
    {attributes, attributes},
    {include_total_count, flag},
    {search, text}
]).

-doc "Returns the first page of the roles, as `list/2` does.".
-spec list(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:role_read())} | {error, permitio:error()}.
list(Client) ->
    list(Client, #{}).

-doc "Returns one page of the roles that the options select.".
-spec list(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:role_read())} | {error, permitio:error()}.
list(Client, Options) ->
    permitio_call:page(Client, list_request(Options)).

-doc "Returns an iterator over all roles, as `all/2` does.".
-spec all(permitio:client()) -> permitio_pages:iterator(permitio_models:role_read()).
all(Client) ->
    all(Client, #{}).

-doc """
Returns an iterator over all roles that the options select. Read it with `m:permitio_pages`.

The API sorts the roles by the time of creation, which is the same for all roles of one
`bulk_replace/2`. If these fill more than one page, the iterator can miss a role or give it twice,
also when nothing changes. Before you act on a role that is missing, ask for it with `get/2`.

A wrong option is an error of the first page.
""".
-spec all(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:role_read()).
all(Client, Options) ->
    permitio_call:all(Client, list_request(Options)).

list_request(Options) ->
    #{
        operation => ~"list_roles",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/roles",
        options => {?FILTERS, Options},
        reply => {model, role_read}
    }.

-doc "Returns a role. The kind of the error is `not_found` if there is no such role.".
-spec get(permitio:client(), Role :: binary()) ->
    {ok, permitio_models:role_read()} | {error, permitio:error()}.
get(Client, Role) ->
    permitio_call:run(Client, #{
        operation => ~"get_role",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/roles/{role_id}",
        args => #{role_id => Role},
        reply => {model, role_read}
    }).

-doc """
Creates a role. Returns the role as the API stored it.

The kind of the error is:

- `conflict` if there is already a tenant role, a user set or a resource with this key.
- `not_found` if the role names a permission or a role that does not exist.
""".
-spec create(permitio:client(), permitio_models:role_create()) ->
    {ok, permitio_models:role_read()} | {error, permitio:error()}.
create(Client, Role) ->
    permitio_call:run(Client, #{
        operation => ~"create_role",
        method => post,
        path => ~"/v2/schema/{proj_id}/{env_id}/roles",
        body => {{model, role_create}, ~"role", Role},
        reply => {model, role_read}
    }).

-doc """
Changes a role, and returns the role after the change.

What the map leaves out stays as it is, and `null` clears a field. Each field that the map has
replaces the whole old value, except for `granted_to`: see
`t:permitio_models:derived_role_block_edit/0`. To add or remove single permissions, use
`assign_permissions/3` and `remove_permissions/3`.

The kind of the error is `not_found` if there is no such role, or if the map names a permission or a
role that does not exist.
""".
-spec update(permitio:client(), Role :: binary(), permitio_models:role_update()) ->
    {ok, permitio_models:role_read()} | {error, permitio:error()}.
update(Client, Role, Update) ->
    permitio_call:run(Client, #{
        operation => ~"update_role",
        method => patch,
        path => ~"/v2/schema/{proj_id}/{env_id}/roles/{role_id}",
        args => #{role_id => Role},
        body => {{model, role_update}, ~"update", Update},
        reply => {model, role_read}
    }).

-doc """
Deletes a role with everything that belongs to it: its permissions, its assignments to users and its
condition set rules. The roles that extend it stay, without the permissions that they had from it.

The kind of the error is `not_found` if there is no such role. If the call was sent again after a
failure, a role that is gone by then counts as deleted.
""".
-spec delete(permitio:client(), Role :: binary()) -> ok | {error, permitio:error()}.
delete(Client, Role) ->
    permitio_call:run(Client, #{
        operation => ~"delete_role",
        method => delete,
        path => ~"/v2/schema/{proj_id}/{env_id}/roles/{role_id}",
        args => #{role_id => Role}
    }).

-doc """
Returns the roles that a role extends, those that they extend, and so on. The kind of the error is
`not_found` if there is no such role.
""".
-spec ancestors(permitio:client(), Role :: binary()) ->
    {ok, [permitio_models:role_read()]} | {error, permitio:error()}.
ancestors(Client, Role) ->
    permitio_call:run(Client, #{
        operation => ~"get_role_ancestors",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/roles/{role_id}/ancestors",
        args => #{role_id => Role},
        reply => {items, ~"roles", {model, role_read}}
    }).

-doc """
Returns the roles that extend a role, those that extend them, and so on. The kind of the error is
`not_found` if there is no such role.
""".
-spec descendants(permitio:client(), Role :: binary()) ->
    {ok, [permitio_models:role_read()]} | {error, permitio:error()}.
descendants(Client, Role) ->
    permitio_call:run(Client, #{
        operation => ~"get_role_descendants",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/roles/{role_id}/descendants",
        args => #{role_id => Role},
        reply => {items, ~"roles", {model, role_read}}
    }).

-doc """
Adds permissions to a role, which keeps those that it has. Returns the role after the change.

Each permission is an action or an action group with its resource, such as `~"document:read"`. The
kind of the error is `not_found` if there is no such role or permission.
""".
-spec assign_permissions(permitio:client(), Role :: binary(), Permissions :: [binary()]) ->
    {ok, permitio_models:role_read()} | {error, permitio:error()}.
assign_permissions(Client, Role, Permissions) ->
    permitio_call:run(Client, #{
        operation => ~"assign_permissions_to_role",
        method => post,
        path => ~"/v2/schema/{proj_id}/{env_id}/roles/{role_id}/permissions",
        args => #{role_id => Role},
        field => ~"permissions",
        body => {{list, string}, ~"permissions", Permissions},
        reply => {model, role_read}
    }).

-doc """
Removes permissions from a role. Returns the role after the change.

Each permission is an action or an action group with its resource, such as `~"document:read"`.
Permissions that the role does not have are skipped. The kind of the error is `not_found` if there
is no such role.
""".
-spec remove_permissions(permitio:client(), Role :: binary(), Permissions :: [binary()]) ->
    {ok, permitio_models:role_read()} | {error, permitio:error()}.
remove_permissions(Client, Role, Permissions) ->
    permitio_call:run(Client, #{
        operation => ~"remove_permissions_from_role",
        method => delete,
        path => ~"/v2/schema/{proj_id}/{env_id}/roles/{role_id}/permissions",
        args => #{role_id => Role},
        field => ~"permissions",
        body => {{list, string}, ~"permissions", Permissions},
        reply => {model, role_read}
    }).

-doc """
Creates each role that does not exist, and replaces each one that does. The list has at least one
role, and each role once. It can have tenant roles and, with the field `resource`, roles of
resources. Other roles stay as they are. If the API answers with an error, it changed nothing. The
API limits how many one call takes, see
[bulk limits](https://docs.permit.io/how-to/bulk-operations#bulk-limits).

This is not an `update/3`. A role that exists loses its description, its attributes and its
permissions for single actions if the map leaves them out. It keeps the roles that it extends, its
derivations and its action groups. To change the settings of a derivation that the role already has,
use an update of the role, as `t:permitio_models:derived_role_block_edit/0` says.

It returns the keys of the roles that the call created and of those that it replaced, in no
particular order. The key of a role of a resource has the form `document#editor`. The client sends
the request again after a server error or a lost reply. The roles that an earlier request created
are then in `updated`, not in `created`.

The kind of the error is `not_found` if a role names a resource, an action or a role that does not
exist.
""".
-spec bulk_replace(permitio:client(), [permitio_models:role_create_bulk()]) ->
    {ok, permitio_models:role_create_bulk_operation_result()} | {error, permitio:error()}.
bulk_replace(Client, Roles) ->
    permitio_call:run(Client, #{
        operation => ~"bulk_create_or_replace_roles",
        method => put,
        path => ~"/v2/schema/{proj_id}/{env_id}/bulk/roles",
        field => ~"operations",
        body => {{list, {model, role_create_bulk}}, ~"roles", Roles},
        reply => {model, role_create_bulk_operation_result}
    }).
