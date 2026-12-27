-module(permitio_user_invites).
-moduledoc """
The invites for people to become users with a role in a tenant.

```erlang
{ok, #{id := RoleId}} = permitio_roles:get(my_permit, ~"viewer"),
{ok, #{id := TenantId}} = permitio_tenants:get(my_permit, ~"acme"),
{ok, #{id := Invite}} = permitio_user_invites:create(my_permit, #{
    email => ~"alice@example.com", role_id => RoleId, tenant_id => TenantId, status => ~"pending"
}),
{ok, _} = permitio_user_invites:approve(my_permit, Invite, #{
    email => ~"alice@example.com", key => ~"alice"
}).
```

An invite has the IDs of the role and the tenant, and not their keys. A function for one invite
takes the ID of the invite.

These functions always ask the Permit API, also if the option `facts_via_pdp` of the client is set.

No print or log shows the email and the names in an invite, nor the personal data of a user that
`approve/3` returns. Call such a value to read it, for example `Email()`, or open all of them with
`permitio:reveal/1`.
""".

-export([list/1, list/2, all/1, all/2, get/2, create/2, update/3, delete/2, approve/3]).
-export_type([list_options/0]).

-doc """
The options of `list/2` and `all/2`. All can be left out.

- `role`: only the invites to this role, as its key or ID.
- `tenant`: only the invites to this tenant, as its key or ID.
- `search`: only the invites whose email, key, first name or last name has this text, in upper or
  lower case.
- `page`: the number of the page, from 1. `all/2` starts there. Default: 1.
- `per_page`: how many invites a page has, at most 100. Default: 30, and 100 for `all/2`.
""".
-type list_options() :: #{
    role => binary(),
    tenant => binary(),
    search => binary(),
    page => pos_integer(),
    per_page => pos_integer()
}.

-define(FILTERS, [{role, text}, {tenant, text}, {search, text}]).

-doc "Returns the first page of the invites, as `list/2` does.".
-spec list(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:user_invite_read())} | {error, permitio:error()}.
list(Client) ->
    list(Client, #{}).

-doc """
Returns one page of the invites that the options select. The kind of the error is `not_found` if
they name a role or a tenant that does not exist.
""".
-spec list(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:user_invite_read())} | {error, permitio:error()}.
list(Client, Options) ->
    permitio_call:page(Client, list_request(Options)).

-doc "Returns an iterator over all invites. Read it with `m:permitio_pages`.".
-spec all(permitio:client()) -> permitio_pages:iterator(permitio_models:user_invite_read()).
all(Client) ->
    all(Client, #{}).

-doc """
Returns an iterator over all invites that the options select. Read it with `m:permitio_pages`.

A wrong option is an error of the first page, and so is a role or a tenant that does not exist.
""".
-spec all(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:user_invite_read()).
all(Client, Options) ->
    permitio_call:all(Client, list_request(Options)).

list_request(Options) ->
    #{
        operation => ~"list_user_invites",
        method => get,
        path => ~"/v2/facts/{proj_id}/{env_id}/user_invites",
        options => {?FILTERS, Options},
        reply => {model, user_invite_read}
    }.

-doc "Returns an invite. The kind of the error is `not_found` if there is no such invite.".
-spec get(permitio:client(), Invite :: binary()) ->
    {ok, permitio_models:user_invite_read()} | {error, permitio:error()}.
get(Client, Invite) ->
    permitio_call:run(Client, #{
        operation => ~"get_user_invite",
        method => get,
        path => ~"/v2/facts/{proj_id}/{env_id}/user_invites/{user_invite_id}",
        args => #{user_invite_id => Invite},
        reply => {model, user_invite_read}
    }).

-doc """
Creates an invite, and returns it as the API stored it. The API sends no email.

To make the person a user, call `approve/3`.
""".
-spec create(permitio:client(), permitio_models:user_invite_create()) ->
    {ok, permitio_models:user_invite_read()} | {error, permitio:error()}.
create(Client, Invite) ->
    permitio_call:run(Client, #{
        operation => ~"create_user_invite",
        method => post,
        path => ~"/v2/facts/{proj_id}/{env_id}/user_invites",
        body => {{model, user_invite_create}, ~"invite", Invite},
        reply => {model, user_invite_read}
    }).

-doc """
Changes an invite, and returns the invite after the change.

The map needs every field. For the key, the names and the resource instance, `null` clears the
field. To change one field, take the others from an invite:

```erlang
{ok, Invite} = permitio_user_invites:get(my_permit, Id),
Fields = maps:with(
    [email, first_name, key, last_name, resource_instance_id, role_id, status, tenant_id], Invite
),
{ok, _} = permitio_user_invites:update(my_permit, Id, Fields#{first_name := ~"Alice"}).
```

The API only stores a new status. With the status `~"approved"` the invite counts as approved, but
there is no user and no role assignment. Use `approve/3` instead.

The kind of the error is `not_found` if there is no such invite.
""".
-spec update(permitio:client(), Invite :: binary(), permitio_models:user_invite_update()) ->
    {ok, permitio_models:user_invite_read()} | {error, permitio:error()}.
update(Client, Invite, Update) ->
    permitio_call:run(Client, #{
        operation => ~"update_user_invite",
        method => patch,
        path => ~"/v2/facts/{proj_id}/{env_id}/user_invites/{user_invite_id}",
        args => #{user_invite_id => Invite},
        body => {{model, user_invite_update}, ~"update", Update},
        reply => {model, user_invite_read}
    }).

-doc """
Deletes an invite.

The kind of the error is `not_found` if there is no such invite. If the call was sent again after a
failure, an invite that is gone by then counts as deleted.
""".
-spec delete(permitio:client(), Invite :: binary()) -> ok | {error, permitio:error()}.
delete(Client, Invite) ->
    permitio_call:run(Client, #{
        operation => ~"delete_user_invite",
        method => delete,
        path => ~"/v2/facts/{proj_id}/{env_id}/user_invites/{user_invite_id}",
        args => #{user_invite_id => Invite}
    }).

-doc """
Approves an invite. This creates the user, adds it to the tenant of the invite and assigns it the
role of the invite.

The map needs the key of the user, and the email, which must be that of the invite. If there is
already a user with the key, the API uses that user. If that user has another email or none, the API
stores the email and the attributes of the approval. If the user has the same email already, the API
ignores the attributes without an error. In that case, set them with `permitio_users:update/3`.

It returns the user, without the role that this call assigned. `permitio_users:get/2` returns the
user with it. For a role on a resource instance, use `permitio_users:get_assigned_roles/2`.

The kind of the error is `not_found` if there is no such invite.

An invite that is approved already, or another email than that of the invite, gives the kind `api`
with the status 400. What the server wrote can have personal data, so `message` does not repeat it,
and `detail`, `fields` and `additional_info` are hidden values: `Detail()` reads the text.
""".
-spec approve(permitio:client(), Invite :: binary(), permitio_models:user_invite_approve()) ->
    {ok, permitio_models:user_read()} | {error, permitio:error()}.
approve(Client, Invite, Approval) ->
    permitio_call:run(Client, #{
        operation => ~"approve_user_invite",
        method => post,
        path => ~"/v2/facts/{proj_id}/{env_id}/user_invites/{user_invite_id}/approve",
        args => #{user_invite_id => Invite},
        body => {{model, user_invite_approve}, ~"approval", Approval},
        reply => {model, user_read},
        private_reply =>
            {400, <<
                "Check that the invite is not approved already, and that the email is that of the ",
                "invite"
            >>}
    }).
