-module(permitio_resource_roles).
-moduledoc """
The roles of a resource, and their derivations. A user has such a role on one instance of the
resource, such as `editor` on one document.

```erlang
{ok, _} = permitio_resource_roles:create(my_permit, ~"document", #{
    key => ~"editor", name => ~"Editor", permissions => [~"read", ~"write"]
}),
{ok, _} = permitio_resource_roles:create_role_derivation(my_permit, ~"document", ~"editor", #{
    role => ~"owner", on_resource => ~"folder", linked_by_relation => ~"parent"
}).
```

A role derivation gives the role to users who have another role on a related resource. In this
example, the owner of a folder is an editor of each document in it. The relation comes from
`m:permitio_resource_relations`.

The functions take the key or the ID of the resource and of the role. For the roles that a user has
in a tenant, use `m:permitio_roles`. To give a role to a user, use `permitio_users:assign_role/3`.

No print or log shows the attributes of a role in a reply. Call the value to read it, for example
`Attributes()`, or open the whole reply with `permitio:reveal/1`.
""".

-export([list/2, list/3, all/2, all/3, get/3, create/3, update/4, delete/3]).
-export([ancestors/3, descendants/3, assign_permissions/4, remove_permissions/4]).
-export([create_role_derivation/4, delete_role_derivation/4, update_role_derivation_conditions/4]).
-export_type([list_options/0]).

-doc """
The options of `list/3` and `all/3`. All can be left out.

- `page`: the number of the page, from 1. `all/3` starts there. Default: 1.
- `per_page`: how many roles a page has, at most 100. Default: 30, and 100 for `all/3`.
""".
-type list_options() :: #{
    page => pos_integer(),
    per_page => pos_integer()
}.

-doc "Returns the first page of the roles of a resource, as `list/3` does.".
-spec list(permitio:client(), Resource :: binary()) ->
    {ok, permitio_pages:page(permitio_models:resource_role_read())} | {error, permitio:error()}.
list(Client, Resource) ->
    list(Client, Resource, #{}).

-doc """
Returns one page of the roles of a resource. It is empty if there is no such resource. The counts of
the page are always `null`.
""".
-spec list(permitio:client(), Resource :: binary(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:resource_role_read())} | {error, permitio:error()}.
list(Client, Resource, Options) ->
    permitio_call:page(Client, list_request(Resource, Options)).

-doc "Returns an iterator over all roles of a resource, as `all/3` does.".
-spec all(permitio:client(), Resource :: binary()) ->
    permitio_pages:iterator(permitio_models:resource_role_read()).
all(Client, Resource) ->
    all(Client, Resource, #{}).

-doc """
Returns an iterator over all roles of a resource, from the page that the options name. Read it with
`m:permitio_pages`.

There are none if there is no such resource. A wrong option is an error of the first page.
""".
-spec all(permitio:client(), Resource :: binary(), list_options()) ->
    permitio_pages:iterator(permitio_models:resource_role_read()).
all(Client, Resource, Options) ->
    permitio_call:all(Client, list_request(Resource, Options)).

list_request(Resource, Options) ->
    #{
        operation => ~"list_resource_roles",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/roles",
        args => #{resource_id => Resource},
        options => {[], Options},
        reply => {model, resource_role_read}
    }.

-doc """
Returns a role of a resource. The kind of the error is `not_found` if there is no such resource or
role.
""".
-spec get(permitio:client(), Resource :: binary(), Role :: binary()) ->
    {ok, permitio_models:resource_role_read()} | {error, permitio:error()}.
get(Client, Resource, Role) ->
    permitio_call:run(Client, #{
        operation => ~"get_resource_role",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/roles/{role_id}",
        args => #{resource_id => Resource, role_id => Role},
        reply => {model, resource_role_read}
    }).

-doc """
Creates a role of a resource. Returns the role as the API stored it.

The kind of the error is:

- `conflict` if the resource already has a role with this key.
- `not_found` if there is no such resource, or if the role names a permission or a role that the
  resource does not have.
""".
-spec create(permitio:client(), Resource :: binary(), permitio_models:resource_role_create()) ->
    {ok, permitio_models:resource_role_read()} | {error, permitio:error()}.
create(Client, Resource, Role) ->
    permitio_call:run(Client, #{
        operation => ~"create_resource_role",
        method => post,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/roles",
        args => #{resource_id => Resource},
        body => {{model, resource_role_create}, ~"role", Role},
        reply => {model, resource_role_read}
    }).

-doc """
Changes a role of a resource, and returns the role after the change.

What the map leaves out stays as it is, and `null` clears a field. Each field that the map has
replaces the whole old value, except for `granted_to`: see
`t:permitio_models:derived_role_block_edit/0`. To add or remove single permissions, use
`assign_permissions/4` and `remove_permissions/4`.

The kind of the error is `not_found` if there is no such resource or role, or if the map names a
permission or a role that the resource does not have.
""".
-spec update(
    permitio:client(),
    Resource :: binary(),
    Role :: binary(),
    permitio_models:resource_role_update()
) ->
    {ok, permitio_models:resource_role_read()} | {error, permitio:error()}.
update(Client, Resource, Role, Update) ->
    permitio_call:run(Client, #{
        operation => ~"update_resource_role",
        method => patch,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/roles/{role_id}",
        args => #{resource_id => Resource, role_id => Role},
        body => {{model, resource_role_update}, ~"update", Update},
        reply => {model, resource_role_read}
    }).

-doc """
Deletes a role of a resource with everything that belongs to it: its permissions, its assignments to
users and its derivations. The API also deletes the derivations that give other roles to users who
have this one. The roles that extend it stay, without the permissions that they had from it.

The kind of the error is `not_found` if there is no such resource or role. If the call was sent
again after a failure, a role that is gone by then counts as deleted.
""".
-spec delete(permitio:client(), Resource :: binary(), Role :: binary()) ->
    ok | {error, permitio:error()}.
delete(Client, Resource, Role) ->
    permitio_call:run(Client, #{
        operation => ~"delete_resource_role",
        method => delete,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/roles/{role_id}",
        args => #{resource_id => Resource, role_id => Role}
    }).

-doc """
Returns the roles that a role extends, those that they extend, and so on. The kind of the error is
`not_found` if there is no such resource or role.
""".
-spec ancestors(permitio:client(), Resource :: binary(), Role :: binary()) ->
    {ok, [permitio_models:resource_role_read()]} | {error, permitio:error()}.
ancestors(Client, Resource, Role) ->
    permitio_call:run(Client, #{
        operation => ~"get_resource_role_ancestors",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/roles/{role_id}/ancestors",
        args => #{resource_id => Resource, role_id => Role},
        reply => {items, ~"roles", {model, resource_role_read}}
    }).

-doc """
Returns the roles that extend a role, those that extend them, and so on. The kind of the error is
`not_found` if there is no such resource or role.
""".
-spec descendants(permitio:client(), Resource :: binary(), Role :: binary()) ->
    {ok, [permitio_models:resource_role_read()]} | {error, permitio:error()}.
descendants(Client, Resource, Role) ->
    permitio_call:run(Client, #{
        operation => ~"get_resource_role_descendants",
        method => get,
        path =>
            ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/roles/{role_id}/descendants",
        args => #{resource_id => Resource, role_id => Role},
        reply => {items, ~"roles", {model, resource_role_read}}
    }).

-doc """
Adds permissions to a role of a resource, which keeps those that it has. Returns the role after the
change.

Each permission is only the key of an action or an action group of the resource, such as `~"read"`
and not `~"document:read"`. The kind of the error is `not_found` if there is no such resource, role,
action or action group.
""".
-spec assign_permissions(
    permitio:client(), Resource :: binary(), Role :: binary(), Permissions :: [binary()]
) ->
    {ok, permitio_models:resource_role_read()} | {error, permitio:error()}.
assign_permissions(Client, Resource, Role, Permissions) ->
    permitio_call:run(Client, #{
        operation => ~"assign_permissions_to_resource_role",
        method => post,
        path =>
            ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/roles/{role_id}/permissions",
        args => #{resource_id => Resource, role_id => Role},
        field => ~"permissions",
        body => {{list, string}, ~"permissions", Permissions},
        reply => {model, resource_role_read}
    }).

-doc """
Removes permissions from a role of a resource. Returns the role after the change.

Each permission is only the key of an action or an action group of the resource, such as `~"read"`
and not `~"document:read"`. Permissions that the role does not have are skipped without an error,
and so is a permission that is given with its resource. The kind of the error is `not_found` if
there is no such resource or role.
""".
-spec remove_permissions(
    permitio:client(), Resource :: binary(), Role :: binary(), Permissions :: [binary()]
) ->
    {ok, permitio_models:resource_role_read()} | {error, permitio:error()}.
remove_permissions(Client, Resource, Role, Permissions) ->
    permitio_call:run(Client, #{
        operation => ~"remove_permissions_from_resource_role",
        method => delete,
        path =>
            ~"/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/roles/{role_id}/permissions",
        args => #{resource_id => Resource, role_id => Role},
        field => ~"permissions",
        body => {{list, string}, ~"permissions", Permissions},
        reply => {model, resource_role_read}
    }).

-doc """
Creates a role derivation, which gives a role to users who have another role on a related resource.
Returns the rule.

`Resource` and `Role` are the role that users get. The rule names the role that they must have, its
resource, and the relation between the two resources.

The API does not keep the settings of the rule, so users have the role without them from this call
on. For a rule with settings, use `update/4` instead: give it all rules that the role is to have in
`granted_to`, with the settings of the new one.

The kind of the error is:

- `conflict` if the role already has this derivation.
- `not_found` if there is no such resource, role or relation.
""".
-spec create_role_derivation(
    permitio:client(),
    Resource :: binary(),
    Role :: binary(),
    permitio_models:derived_role_rule_create()
) ->
    {ok, permitio_models:derived_role_rule_read()} | {error, permitio:error()}.
create_role_derivation(Client, Resource, Role, Rule) ->
    permitio_call:run(Client, #{
        operation => ~"create_implicit_grant",
        method => post,
        path => <<
            "/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/roles/{role_id}"
            "/implicit_grants"
        >>,
        args => #{resource_id => Resource, role_id => Role},
        body => {{model, derived_role_rule_create}, ~"rule", Rule},
        reply => {model, derived_role_rule_read}
    }).

-doc """
Deletes a role derivation. `Resource` and `Role` are the role that users get, and the rule is as in
`create_role_derivation/4`.

The kind of the error is `not_found` if there is no such resource, role or derivation. An earlier
attempt of the same call may have deleted the derivation, so `not_found` can mean that too.
""".
-spec delete_role_derivation(
    permitio:client(),
    Resource :: binary(),
    Role :: binary(),
    permitio_models:derived_role_rule_delete()
) ->
    ok | {error, permitio:error()}.
delete_role_derivation(Client, Resource, Role, Rule) ->
    permitio_call:run(Client, #{
        operation => ~"delete_implicit_grant",
        method => delete,
        path => <<
            "/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/roles/{role_id}"
            "/implicit_grants"
        >>,
        args => #{resource_id => Resource, role_id => Role},
        body => {{model, derived_role_rule_delete}, ~"rule", Rule}
    }).

-doc """
Replaces the conditions for all derivations of a role, including those that it gets later. Returns
the conditions after the change.

`Resource` and `Role` are the role that users get. The kind of the error is `not_found` if there is
no such resource or role.
""".
-spec update_role_derivation_conditions(
    permitio:client(),
    Resource :: binary(),
    Role :: binary(),
    permitio_models:role_derivation_settings()
) ->
    {ok, permitio_models:role_derivation_settings()} | {error, permitio:error()}.
update_role_derivation_conditions(Client, Resource, Role, Conditions) ->
    permitio_call:run(Client, #{
        operation => ~"update_implicit_grants_conditions",
        method => put,
        path => <<
            "/v2/schema/{proj_id}/{env_id}/resources/{resource_id}/roles/{role_id}"
            "/implicit_grants/conditions"
        >>,
        args => #{resource_id => Resource, role_id => Role},
        body => {{model, role_derivation_settings}, ~"conditions", Conditions},
        reply => {model, role_derivation_settings}
    }).
