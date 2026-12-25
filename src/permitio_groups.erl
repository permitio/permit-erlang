-module(permitio_groups).
-moduledoc """
The groups of an environment. The members of a group are users, and they get the roles that the
group has on objects.

```erlang
{ok, _} = permitio_groups:create(my_permit, #{
    group_instance_key => ~"support", group_tenant => ~"acme"
}),
{ok, _} = permitio_groups:assign_role_to_group(my_permit, ~"support", #{
    role => ~"reviewer",
    resource => ~"document",
    resource_instance => ~"report-7",
    tenant => ~"acme"
}),
{ok, _} = permitio_groups:assign_user_to_group(my_permit, ~"alice", ~"support", #{
    tenant => ~"acme"
}).
```

A group can join another group, and its members then get the roles of that group too: see
`join_group/3`.

A group belongs to one tenant, and its users and roles are always assigned in that tenant.

A group is an object of a resource type, which is `group` unless `create/2` names another. The
functions take a group as `~"support"` for the type `group`, as `~"team:support"` for another type,
or by its ID. The `group_instance_key` of a returned group is the key without the type.

The lists of the users, roles, children and parents of a group take the key and not the ID. In them,
name a group with the key `direct` as `~"group:direct"`, because the API reads `direct` alone as
another operation.

The API reads a key in the form of a UUID as an ID. If the key of a group has that form, put
`group:` in front of it too. Otherwise the API does not find the group, and the list of its users is
empty. Only a `t:permitio_models:group_assignment/0` always takes the key alone.

These functions always ask the Permit API, also if the option `facts_via_pdp` of the client is set.
They cannot wait for the PDP, so the next check can still use the old data.
""".

-export([list/1, list/2, all/1, all/2, get/2, create/2, delete/2]).
-export([assign_user_to_group/4, remove_user_from_group/4]).
-export([list_users/2, list_users/3, all_users/2, all_users/3]).
-export([assign_role_to_group/3, remove_role_from_group/3]).
-export([list_roles/2, list_roles/3, all_roles/2, all_roles/3]).
-export([join_group/3, leave_group/3]).
-export([list_children/2, list_children/3, all_children/2, all_children/3]).
-export([list_parents/2, list_parents/3, all_parents/2, all_parents/3]).
-export_type([list_options/0, page_options/0]).

-doc """
The options of `list/2` and `all/2`. All can be left out.

- `resource`: only groups of this resource type, such as `~"group"`, as its key or ID. The API
  answers with status 400 if the type has no role `member`, for example after its last group was
  deleted.
- `search`: only groups whose key has this text.
- `tenant`: only groups of this tenant, as its key or ID.
- `page`: the number of the page, from 1. `all/2` starts there. Default: 1.
- `per_page`: how many groups a page has, at most 100. Default: 30, and 100 for `all/2`.
""".
-type list_options() :: #{
    resource => binary(),
    search => binary(),
    tenant => binary(),
    page => pos_integer(),
    per_page => pos_integer()
}.

-doc """
The options of the lists of one group: its users, roles, children and parents. All can be left out.

- `page`: the number of the page, from 1. An iterator starts there. Default: 1.
- `per_page`: how many items a page has, at most 100. Default: 30, and 100 for an iterator.
""".
-type page_options() :: #{
    page => pos_integer(),
    per_page => pos_integer()
}.

-define(FILTERS, [
    {resource, text},
    {search, text},
    {tenant, text}
]).

-doc "Returns the first page of the groups, as `list/2` does.".
-spec list(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:group_read())} | {error, permitio:error()}.
list(Client) ->
    list(Client, #{}).

-doc "Returns one page of the groups that the options select.".
-spec list(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:group_read())} | {error, permitio:error()}.
list(Client, Options) ->
    permitio_call:page(Client, list_request(Options)).

-doc "Returns an iterator over all groups. Read it with `m:permitio_pages`.".
-spec all(permitio:client()) -> permitio_pages:iterator(permitio_models:group_read()).
all(Client) ->
    all(Client, #{}).

-doc """
Returns an iterator over all groups that the options select. Read it with `m:permitio_pages`.

A wrong option is an error of the first page.
""".
-spec all(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:group_read()).
all(Client, Options) ->
    permitio_call:all(Client, list_request(Options)).

list_request(Options) ->
    #{
        operation => ~"list_direct_group",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/groups/direct",
        options => {?FILTERS, Options},
        reply => {model, group_read}
    }.

-doc "Returns a group. The kind of the error is `not_found` if there is no such group.".
-spec get(permitio:client(), Group :: binary()) ->
    {ok, permitio_models:group_read()} | {error, permitio:error()}.
get(Client, Group) ->
    permitio_call:run(Client, #{
        operation => ~"get_direct_group",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/groups/direct/{group_instance_key}",
        args => #{group_instance_key => Group},
        reply => {model, group_read}
    }).

-doc """
Creates a group, and returns it. If the environment does not have its resource type yet, the API
creates it. If the type has no role `member`, the API also creates that role, without permissions.

The kind of the error is:

- `conflict` if there is already a group with this key.
- `not_found` if the tenant does not exist.
""".
-spec create(permitio:client(), permitio_models:group_create()) ->
    {ok, permitio_models:group_with_members()} | {error, permitio:error()}.
create(Client, Group) ->
    permitio_call:run(Client, #{
        operation => ~"create_group",
        method => post,
        path => ~"/v2/schema/{proj_id}/{env_id}/groups",
        body => {{model, group_create}, ~"group", Group},
        reply => {model, group_with_members}
    }).

-doc """
Deletes a group. Its members lose the roles that they had through it.

If this was the last object of its resource type, the API also deletes the role `member` of the type
with the permissions that you gave it. `create/2` makes the role again, but without permissions.

The kind of the error is `not_found` if there is no such group. If the call was sent again after a
failure, a group that is gone by then counts as deleted.
""".
-spec delete(permitio:client(), Group :: binary()) -> ok | {error, permitio:error()}.
delete(Client, Group) ->
    permitio_call:run(Client, #{
        operation => ~"delete_group",
        method => delete,
        path => ~"/v2/schema/{proj_id}/{env_id}/groups/{group_instance_key}",
        args => #{group_instance_key => Group}
    }).

-doc """
Makes a user a member of a group, and returns the group. The user is given by its key or ID.

The `tenant` of the assignment is the tenant of the group, not one of the user. The API requires it
but does not use it: the user is always assigned in the tenant of the group.

The kind of the error is `not_found` if there is no such group or user.
""".
-spec assign_user_to_group(
    permitio:client(), User :: binary(), Group :: binary(), permitio_models:group_assign_user()
) -> {ok, permitio_models:group_with_members()} | {error, permitio:error()}.
assign_user_to_group(Client, User, Group, Assignment) ->
    permitio_call:run(Client, #{
        operation => ~"assign_user_to_group",
        method => put,
        path => ~"/v2/schema/{proj_id}/{env_id}/groups/{group_instance_key}/users/{user_id}",
        args => #{group_instance_key => Group, user_id => User},
        body => {{model, group_assign_user}, ~"assignment", Assignment},
        reply => {model, group_with_members}
    }).

-doc """
Removes a user from a group. Removing one who is not a member also succeeds. The `tenant` of the
assignment is the tenant of the group, as in `assign_user_to_group/4`.

The kind of the error is `not_found` if there is no such group or user.
""".
-spec remove_user_from_group(
    permitio:client(), User :: binary(), Group :: binary(), permitio_models:group_assign_user()
) -> ok | {error, permitio:error()}.
remove_user_from_group(Client, User, Group, Assignment) ->
    permitio_call:run(Client, #{
        operation => ~"remove_user_from_group",
        method => delete,
        path => ~"/v2/schema/{proj_id}/{env_id}/groups/{group_instance_key}/users/{user_id}",
        args => #{group_instance_key => Group, user_id => User},
        body => {{model, group_assign_user}, ~"assignment", Assignment}
    }).

-doc """
Returns the first page of the users who are members of a group, as `list_users/3` does.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec list_users(permitio:client(), Group :: binary()) ->
    {ok, permitio_pages:page(permitio_models:group_user_read())} | {error, permitio:error()}.
list_users(Client, Group) ->
    list_users(Client, Group, #{}).

-doc """
Returns one page of the users who are members of a group. The group is given by its key, not its ID.
The page has no users if there is no such group.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec list_users(permitio:client(), Group :: binary(), page_options()) ->
    {ok, permitio_pages:page(permitio_models:group_user_read())} | {error, permitio:error()}.
list_users(Client, Group, Options) ->
    permitio_call:page(Client, list_users_request(Group, Options)).

-doc """
Returns an iterator over all users who are members of a group, as `all_users/3` does.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec all_users(permitio:client(), Group :: binary()) ->
    permitio_pages:iterator(permitio_models:group_user_read()).
all_users(Client, Group) ->
    all_users(Client, Group, #{}).

-doc """
Returns an iterator over all users who are members of a group. Read it with `m:permitio_pages`. The
group is given by its key, not its ID. There are no users if there is no such group.

A wrong option is an error of the first page.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec all_users(permitio:client(), Group :: binary(), page_options()) ->
    permitio_pages:iterator(permitio_models:group_user_read()).
all_users(Client, Group, Options) ->
    permitio_call:all(Client, list_users_request(Group, Options)).

list_users_request(Group, Options) ->
    #{
        operation => ~"list_group_users",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/groups/{group_instance_key}/users",
        args => #{group_instance_key => Group},
        options => {[], Options},
        reply => {model, group_user_read}
    }.

-doc """
Gives a group a role on an object, and returns the group. The members of the group get the role.

If the object does not exist, the API creates it in the tenant of the group. Name the object by its
key: the API reads an ID here as the key of a new object.

The `tenant` of the role is the tenant of the group. The API requires it but does not use it: the
role is always assigned in the tenant of the group.

The kind of the error is:

- `conflict` if the object is in another tenant than the group.
- `not_found` if there is no such group, role or resource type.
""".
-spec assign_role_to_group(
    permitio:client(), Group :: binary(), permitio_models:group_add_role()
) -> {ok, permitio_models:group_with_members()} | {error, permitio:error()}.
assign_role_to_group(Client, Group, Role) ->
    permitio_call:run(Client, #{
        operation => ~"assign_role_to_group",
        method => post,
        path => ~"/v2/schema/{proj_id}/{env_id}/groups/{group_instance_key}/roles",
        resend => if_failed,
        args => #{group_instance_key => Group},
        body => {{model, group_add_role}, ~"role", Role},
        reply => {model, group_with_members}
    }).

-doc """
Takes a role on an object from a group. The `tenant` of the role is the tenant of the group, as in
`assign_role_to_group/3`.

The kind of the error is `not_found` if there is no such group, role or object. If the group does
not have the role, the call either succeeds or fails with this kind too, depending on the roles of
the other groups. An earlier attempt of the same call may have taken the role away, so `not_found`
can mean that too.
""".
-spec remove_role_from_group(
    permitio:client(), Group :: binary(), permitio_models:group_add_role()
) -> ok | {error, permitio:error()}.
remove_role_from_group(Client, Group, Role) ->
    permitio_call:run(Client, #{
        operation => ~"remove_role_from_group",
        method => delete,
        path => ~"/v2/schema/{proj_id}/{env_id}/groups/{group_instance_key}/roles",
        args => #{group_instance_key => Group},
        body => {{model, group_add_role}, ~"role", Role}
    }).

-doc """
Returns the first page of the roles that a group has on objects, as `list_roles/3` does.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec list_roles(permitio:client(), Group :: binary()) ->
    {ok, permitio_pages:page(permitio_models:group_role_read())} | {error, permitio:error()}.
list_roles(Client, Group) ->
    list_roles(Client, Group, #{}).

-doc """
Returns one page of the roles that a group has on objects. The group is given by its key, not its
ID. To review or remove the access of a group, see `all_roles/3`.

The kind of the error is `not_found` if there is no such group.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec list_roles(permitio:client(), Group :: binary(), page_options()) ->
    {ok, permitio_pages:page(permitio_models:group_role_read())} | {error, permitio:error()}.
list_roles(Client, Group, Options) ->
    permitio_call:page(Client, list_roles_request(Group, Options)).

-doc """
Returns an iterator over all roles that a group has on objects, as `all_roles/3` does.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec all_roles(permitio:client(), Group :: binary()) ->
    permitio_pages:iterator(permitio_models:group_role_read()).
all_roles(Client, Group) ->
    all_roles(Client, Group, #{}).

-doc """
Returns an iterator over all roles that a group has on objects. Read it with `m:permitio_pages`.
The group is given by its key, not its ID.

The groups that this group joined are not in this list, and their roles also count for its members.
To review or remove the access of a group, read `permitio_relationship_tuples:all/2` with the group
as the `subject`, such as `~"group:support"`. Each tuple names an object, or a group that this group
joined.

A wrong option is an error of the first page, and so is a group that does not exist.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec all_roles(permitio:client(), Group :: binary(), page_options()) ->
    permitio_pages:iterator(permitio_models:group_role_read()).
all_roles(Client, Group, Options) ->
    permitio_call:all(Client, list_roles_request(Group, Options)).

list_roles_request(Group, Options) ->
    #{
        operation => ~"list_group_roles",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/groups/{group_instance_key}/roles",
        args => #{group_instance_key => Group},
        options => {[], Options},
        reply => {model, group_role_read}
    }.

-doc """
Lets a group join another group of the same resource type, so that its members get the roles of the
group that it joins, and not the reverse. Returns the group that joins.

```erlang
permitio_groups:join_group(my_permit, ~"backend", #{group_instance_key => ~"engineering"}).
```

The members of `backend` now get the roles of `engineering`. The members of `engineering` get
nothing from `backend`. The API calls `engineering` a child of `backend`: see `list_children/3`.

Name the group that is joined by its ID, or by its key without the resource type.

If the reply is lost, the SDK does not send the request again, because the API refuses a group that
has joined already.

The kind of the error is:

- `conflict` if the group has joined the other one already.
- `not_found` if one of the groups does not exist.
""".
-spec join_group(permitio:client(), Member :: binary(), permitio_models:group_assignment()) ->
    {ok, permitio_models:group_with_members()} | {error, permitio:error()}.
join_group(Client, Member, Group) ->
    permitio_call:run(Client, #{
        operation => ~"assign_group_to_group",
        method => put,
        path => ~"/v2/schema/{proj_id}/{env_id}/groups/{group_instance_key}/assign_group",
        resend => if_refused,
        args => #{group_instance_key => Member},
        body => {{model, group_assignment}, ~"group", Group},
        reply => {model, group_with_members}
    }).

-doc """
Lets a group leave a group that it joined with `join_group/3`. Its members lose the roles that they
had through that group. Leaving a group that it has not joined also succeeds. Name the group that is
left by its ID, or by its key without the resource type.

The kind of the error is `not_found` if one of the groups does not exist, or if no group of this
resource type has ever joined another.
""".
-spec leave_group(permitio:client(), Member :: binary(), permitio_models:group_assignment()) ->
    ok | {error, permitio:error()}.
leave_group(Client, Member, Group) ->
    permitio_call:run(Client, #{
        operation => ~"remove_group_from_group",
        method => delete,
        path => ~"/v2/schema/{proj_id}/{env_id}/groups/{group_instance_key}/assign_group",
        args => #{group_instance_key => Member},
        body => {{model, group_assignment}, ~"group", Group}
    }).

-doc """
Returns the first page of the children of a group, as `list_children/3` does.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec list_children(permitio:client(), Group :: binary()) ->
    {ok, permitio_pages:page(permitio_models:group_read())} | {error, permitio:error()}.
list_children(Client, Group) ->
    list_children(Client, Group, #{}).

-doc """
Returns one page of the children of a group: the groups that it has joined. The members of the group
get the roles of its children. The group is given by its key, not its ID.

Name a group from this list by its type and its key, such as `~"team:support"`. Its `id` is the ID
of the relationship between the two groups, not of the group.

The kind of the error is `not_found` if there is no such group.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec list_children(permitio:client(), Group :: binary(), page_options()) ->
    {ok, permitio_pages:page(permitio_models:group_read())} | {error, permitio:error()}.
list_children(Client, Group, Options) ->
    permitio_call:page(Client, list_children_request(Group, Options)).

-doc """
Returns an iterator over all children of a group, as `all_children/3` does.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec all_children(permitio:client(), Group :: binary()) ->
    permitio_pages:iterator(permitio_models:group_read()).
all_children(Client, Group) ->
    all_children(Client, Group, #{}).

-doc """
Returns an iterator over all children of a group: the groups that it has joined, as in
`list_children/3`. Read it with `m:permitio_pages`.

A wrong option is an error of the first page, and so is a group that does not exist.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec all_children(permitio:client(), Group :: binary(), page_options()) ->
    permitio_pages:iterator(permitio_models:group_read()).
all_children(Client, Group, Options) ->
    permitio_call:all(Client, list_children_request(Group, Options)).

list_children_request(Group, Options) ->
    #{
        operation => ~"list_group_children",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/groups/{group_instance_key}/children",
        args => #{group_instance_key => Group},
        options => {[], Options},
        reply => {model, group_read}
    }.

-doc """
Returns the first page of the parents of a group, as `list_parents/3` does.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec list_parents(permitio:client(), Group :: binary()) ->
    {ok, permitio_pages:page(permitio_models:group_read())} | {error, permitio:error()}.
list_parents(Client, Group) ->
    list_parents(Client, Group, #{}).

-doc """
Returns one page of the parents of a group: the groups that have joined it. The members of the
parents get the roles of the group. The group is given by its key, not its ID.

Name a group from this list by its type and its key, such as `~"team:support"`. Its `id` is the ID
of the relationship between the two groups, not of the group.

The kind of the error is `not_found` if there is no such group.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec list_parents(permitio:client(), Group :: binary(), page_options()) ->
    {ok, permitio_pages:page(permitio_models:group_read())} | {error, permitio:error()}.
list_parents(Client, Group, Options) ->
    permitio_call:page(Client, list_parents_request(Group, Options)).

-doc """
Returns an iterator over all parents of a group, as `all_parents/3` does.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec all_parents(permitio:client(), Group :: binary()) ->
    permitio_pages:iterator(permitio_models:group_read()).
all_parents(Client, Group) ->
    all_parents(Client, Group, #{}).

-doc """
Returns an iterator over all parents of a group: the groups that have joined it, as in
`list_parents/3`. Read it with `m:permitio_pages`.

A wrong option is an error of the first page, and so is a group that does not exist.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec all_parents(permitio:client(), Group :: binary(), page_options()) ->
    permitio_pages:iterator(permitio_models:group_read()).
all_parents(Client, Group, Options) ->
    permitio_call:all(Client, list_parents_request(Group, Options)).

list_parents_request(Group, Options) ->
    #{
        operation => ~"list_group_parents",
        method => get,
        path => ~"/v2/schema/{proj_id}/{env_id}/groups/{group_instance_key}/parents",
        args => #{group_instance_key => Group},
        options => {[], Options},
        reply => {model, group_read}
    }.
