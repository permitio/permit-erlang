-module(permitio).
-moduledoc """
The client for Permit.io with its permission checks, and the types that all modules share.

Put one client into a supervisor of your application, and use it by its name from every process:

```erlang
init([]) ->
    {ok, {#{strategy => one_for_one}, [
        permitio:child_spec(#{name => my_permit, pdp_url => ~"http://pdp:7766"})
    ]}}.
```

The API key comes from the option `api_key` or from the environment variable `PERMIT_API_KEY`. In a
script or a shell, start the application first, and link the client to your own process:

```erlang
{ok, _} = application:ensure_all_started(permitio),
{ok, Permit} = permitio:start_link(#{api_key => Key}).
```

`check/4` asks the PDP whether a user may do something:

```erlang
{ok, IsAllowed} = permitio:check(my_permit, UserId, ~"read", ~"document:report-7").
```

Calls run in the process that makes them, so the client is no bottleneck. Each call in progress uses
one connection, and there is no limit for their number.

No function throws for a problem with a request or a reply. It returns `{error, Error}`, see
`t:error/0`.
""".

-export([start_link/1, child_spec/1, stop/1]).
-export([with_timeout/2, with_scope/2, with_scope/3, wait_for_sync/2]).
-export([get_scope/1, reveal/1]).
-export([check/4, check/5, bulk_check/2, filter_objects/4, filter_objects/5]).
-export([check_in_all_tenants/4, check_in_all_tenants/5, check_url/4, check_url/5]).
-export([get_user_tenants/2, get_user_tenants/3, get_user_permissions/2, get_user_permissions/3]).
-export([get_authorized_users/3, get_authorized_users/4]).
-export([get_local_role_assignments/1, get_local_role_assignments/2]).
-export([get_all_local_role_assignments/1, get_all_local_role_assignments/2]).
-export_type([client/0, view/0, options/0, sync_wait/0, scope/0]).
-export_type([error/0, error_kind/0, error_field/0, hidden/1, json/0]).
-export_type([text/0, user/0, resource/0, check/0, context_options/0, permissions_options/0]).
-export_type([tenant_details/0, resource_details/0, object_permissions/0]).
-export_type([authorized_users/0, authorized_user/0]).
-export_type([local_role_assignment/0, local_role_assignment_options/0]).

-doc """
The process of a client on this node, its registered name, or a view of it.

Prefer the name. After a restart by a supervisor the name still works, and the process identifier
does not.
""".
-type client() :: pid() | atom() | view().

-doc """
A client with other settings for some calls. `with_timeout/2`, `with_scope/3` and `wait_for_sync/2`
return one.

It is a value and not a process, so it costs nothing and need not be stopped.
""".
-opaque view() :: permitio_client:view().

-doc """
The options of `start_link/1` and `child_spec/1`. All can be left out.

- `api_key`: a key of an environment, a project or the organization, or a function that returns the
  key. Default: the environment variable `PERMIT_API_KEY`.
- `name`: registers the client under this name.
- `api_url`: the Permit API. Default: `PERMIT_API_URL`, else `https://api.permit.io`.
- `pdp_url`: the PDP, which answers the checks. Default: `PERMIT_PDP_URL`, else
  `http://localhost:7766`.
- `timeout`: milliseconds for a whole call, with all its attempts and waits. Default: 30000.
- `api_timeout`, `pdp_timeout`: the same for the calls to one of the servers. Calls that go through
  the PDP with `facts_via_pdp` have the limit `api_timeout`.
- `max_retries`: how often a failed request is sent again. Default: 3. 0 turns this off.
- `max_backoff`: the longest wait in milliseconds before a request is sent again. Default: 5000. The
  header `Retry-After` of a reply can ask for a longer one.
- `scope`: the project and the environment of all calls, as keys or IDs. Default: those of the API
  key.
- `default_tenant`: the tenant of a resource that names none. Default: `~"default"`. With `none`,
  each resource must name its tenant.
- `context`: goes with every check. The context of a check is merged into it and wins.
- `facts_via_pdp`: sends the calls for users, tenants, role assignments, resource instances and
  relationship tuples through the PDP, also those that only read, except
  `permitio_users:get_assigned_roles/2`. Only the PDP container serves them, and it uses the
  environment of its own API key: `scope` does not count, and a view of `with_scope/3` refuses them.
  They also refuse a key with a backslash, `?`, `#` or an escape such as `%20`, or with a semicolon
  at its end. A container before version 0.9.17 uses only the last value of a filter with several
  values, such as `user` of `permitio_role_assignments:list/2`. Default: `false`.
- `wait_for_sync`: with `facts_via_pdp`, how long the PDP waits until it has a change. Default: what
  the settings of the PDP say, by default 10 seconds.
- `ca_file`: a PEM file with the certificates of the authorities to trust, in place of those of the
  system. A server certificate that signed itself does not work here.
- `api_proxy`, `pdp_proxy`: an HTTP proxy, such as `http://proxy.example.com:3128`. The server needs
  an `https:` URL with a host name. A proxy that asks for a login does not work, and the proxy
  variables of the environment are not read.
- `logger`: a function such as `fun logger:log/2`. For each attempt it gets the level `debug` and a
  map with `method`, `route`, `status`, `duration_ms` and `attempt`, without the URL, headers or a
  body. If two options do not go together well, it gets the level `warning` and a map with `text`.

An environment variable that is empty counts as not set. A key from a file often ends with a line
break, which is refused: cut it with `string:trim/1`.
""".
-type options() :: #{
    api_key => binary() | string() | fun(() -> binary() | string()),
    name => atom(),
    api_url => binary() | string(),
    pdp_url => binary() | string(),
    timeout => pos_integer(),
    api_timeout => pos_integer(),
    pdp_timeout => pos_integer(),
    max_retries => non_neg_integer(),
    max_backoff => non_neg_integer(),
    scope => #{project := binary(), environment => binary()},
    default_tenant => binary() | none,
    context => map(),
    facts_via_pdp => boolean(),
    wait_for_sync => sync_wait(),
    ca_file => file:filename_all(),
    api_proxy => binary() | string(),
    pdp_proxy => binary() | string(),
    logger => fun((logger:level(), map()) -> term())
}.

-doc """
How many milliseconds the PDP waits until it has a change, and what it does when they are over.

With `fail` the call then returns an error, although the change was made. With `ignore` it succeeds.
A number alone in the option `wait_for_sync` lets the PDP decide. A number alone in
`wait_for_sync/2` keeps what the option says.

With 0 the PDP does not wait. Use `{0, ignore}` to skip the wait of a client that has `fail`.

Keep the wait well below 60 seconds. After that time, the PDP by default ends the call with status
502, even if the change was made.
""".
-type sync_wait() :: non_neg_integer() | {non_neg_integer(), ignore | fail}.

-doc """
A project and an environment, as keys or IDs.

- `project`: `null` for an API key of the organization, if nothing else names a project.
- `environment`: `null` for a scope that has only a project, and for an API key of the organization
  or of a project, if nothing else names an environment.
""".
-type scope() :: #{project := binary() | null, environment := binary() | null}.

-doc """
Why a call failed. `kind` is for a `case`, and `message` for a log.

```erlang
case permitio_users:get(Client, Key) of
    {ok, User} -> User;
    {error, #{kind := not_found}} -> none;
    {error, #{message := Message}} -> exit({permit, Message})
end.
```

`operation` is the name of the operation, and `message` starts with it. The other fields are there
only if the server sent them: `status` of the reply, `code` such as `~"DUPLICATE_ENTITY"`, `detail`,
`request_id` for the support of Permit.io, `fields` that the API refused, `additional_info`, and
`retry_after` in milliseconds with the kind `rate_limited`.

`detail`, `fields` and `additional_info` are what the server wrote. They are hidden values only for
the status 400 of `permitio_user_invites:approve/3`, where they can have personal data.

No field holds the API key. A minor version can add fields.
""".
-type error() :: #{
    kind := error_kind(),
    operation := binary(),
    message := binary(),
    status => 100..999,
    code => binary(),
    detail => binary() | hidden(binary()),
    request_id => binary(),
    fields => [error_field()] | hidden([error_field()]),
    additional_info => json() | hidden(json()),
    retry_after => non_neg_integer()
}.

-doc """
The kind of an error. A minor version can add one, so keep a last clause.

- `unauthorized`, `forbidden`, `not_found`, `conflict`, `validation`, `rate_limited`: the status
  401, 403, 404, 409, 422 or 429.
- `server`: a status from 500. `api`: another error status.
- `connection`: no reply, because the connection was refused or cut, or for a problem with the name
  of the host, TLS or the proxy.
- `timeout`: the time limit of the call was over.
- `unexpected_response`: a reply that the client cannot use.
- `invalid_argument`, `invalid_config`: refused before a request was sent.
- `closed`: the client is not running, or was stopped during the call.
""".
-type error_kind() ::
    unauthorized
    | forbidden
    | not_found
    | conflict
    | validation
    | rate_limited
    | server
    | api
    | connection
    | timeout
    | unexpected_response
    | invalid_argument
    | invalid_config
    | closed.

-doc """
A field that the API refused.

- `location`: where the field is, such as `~"body.key"`. Empty if the server does not say it.
- `message`: what is wrong with it, for people to read.
- `type`: the kind of the problem, as the server names it. Not in the map if the server sends none.
""".
-type error_field() :: #{location := binary(), message := binary(), type => binary()}.

-doc """
A credential or personal data in a reply. No print, log or crash report shows the value.

Call it to read the value: `Email()`. `reveal/1` opens all of them in a reply. A hidden value can go
into a request as it is, also as the user of a check: `check(Client, Email, Action, Resource)`. No
error of the check repeats it.

Do not store it, and do not send it to another node: once a changed version of this package was
loaded, calling an old hidden value can fail. Store what `reveal/1` returns.
""".
-type hidden(Value) :: fun(() -> Value).

-doc "A JSON value in a reply. The names in its objects are binaries.".
-type json() :: null | boolean() | number() | binary() | [json()] | #{binary() => json()}.

-doc "A text of a user, which a reply can give as a hidden value.".
-type text() :: binary() | hidden(binary()).

-doc """
The user of a check: the key, or a map with the key and more about the user. The key can be a hidden
value of a reply.

- `key`: the key of the user in Permit, by which the PDP finds the roles of the user.
- `attributes`: for attribute-based rules. They count for this call only. In the PDP container they
  win over the stored attributes of the same name.
- `email`, `first_name`, `last_name`: only your own policy code can read them. To change the email
  that attribute-based rules read, update the user in Permit. `null` counts as not set.

A part of a user that this SDK read works as it is: `maps:with([key, email, attributes], User)`.
""".
-type user() ::
    binary()
    | #{
        key := text(),
        attributes => map() | hidden(map()),
        email => text() | null,
        first_name => text() | null,
        last_name => text() | null
    }.

-doc """
The resource of a check: one object, or a whole type.

`~"document:report-7"` is an object, and `~"document"` is a type. A map can say more:

- `type`: the key of the resource type, without a colon.
- `key`: the key of the object. Without it, the check is about the whole type.
- `tenant`: the key of the tenant. Default: the option `default_tenant` of the client. Take it from
  your own data, and not from the request of a user.
- `attributes`: count for this call only. In the PDP container they win over the stored
  attributes of the same name.
- `context`: only your own policy code can read it, and attribute-based rules cannot. The client
  adds the tenant as `tenant`, unless the context has that name or the call is
  `check_in_all_tenants/4`.
""".
-type resource() ::
    binary()
    | #{
        type := binary(),
        key => binary(),
        tenant => binary(),
        attributes => map() | hidden(map()),
        context => map()
    }.

-doc """
One check of `bulk_check/2`: may this user do this action on this resource?

- `user`: who acts.
- `action`: the key of the action, such as `~"read"`.
- `resource`: what the user acts on.
- `context`: what the policy can read about this check, as in `t:context_options/0`. It is for this
  check only.
""".
-type check() :: #{
    user := user(),
    action := binary(),
    resource := resource(),
    context => map()
}.

-doc """
The option of most checks.

`context` is what the policy can read about this call, such as an IP address. It is merged into the
option `context` of the client at every depth, and wins.
""".
-type context_options() :: #{context => map()}.

-doc """
What `get_user_permissions/3` lists.

An option that is left out does not narrow the result, so an empty list is refused.

- `tenants`: only in these tenants.
- `resources`: only on these objects, such as `~"document:report-7"`.
- `resource_types`: only for these types.
- `context`: is merged as in `t:context_options/0`. `get_user_permissions/3` says what the PDP
  reads of it.
""".
-type permissions_options() :: #{
    tenants => [binary()],
    resources => [binary()],
    resource_types => [binary()],
    context => map()
}.

-doc """
Which role assignments of the PDP container to list, and which page. All can be left out.

- `user`: only the assignments of this user, by its key.
- `role`: only the assignments of this role, by its key.
- `tenant`: only the assignments in this tenant, by its key.
- `resource`: only the assignments on objects of this resource type, by its key.
- `resource_instance`: only the assignments on this object, such as `~"document:report-7"`.
- `page`: the number of the page, from 1. Default: 1. `get_all_local_role_assignments/2` starts
  there.
- `per_page`: how many assignments a page has, at most 100. Default: 30, and 100 for
  `get_all_local_role_assignments/2`.
""".
-type local_role_assignment_options() :: #{
    user => binary(),
    role => binary(),
    tenant => binary(),
    resource => binary(),
    resource_instance => binary(),
    page => pos_integer(),
    per_page => pos_integer()
}.

-doc """
A tenant in a reply of the PDP.

- `key`: the key of the tenant.
- `attributes`: the attributes of the tenant that the PDP knows.
""".
-type tenant_details() :: #{key := binary(), attributes := hidden(map())}.

-doc """
An object in a reply of the PDP.

- `type`: the key of the resource type, such as `~"document"`.
- `key`: the key of the object, without its type.
- `attributes`: the attributes of the object that the PDP knows.
""".
-type resource_details() :: #{type := binary(), key := binary(), attributes := hidden(map())}.

-doc """
What a user may do in one tenant or on one object.

- `permissions`: each with its resource type, such as `~"document:read"`.
- `roles`: the roles in the tenant or on the object. The cloud PDP can write a role in a tenant as
  `~"__tenant#viewer"`.
- `tenant`: the tenant, or the one of the object. `null` if the reply does not name it.
- `resource`: the object. `null` for a tenant, and for some objects on which only attribute-based
  rules allow something.
""".
-type object_permissions() :: #{
    permissions := [binary()],
    roles := [binary()],
    tenant := tenant_details() | null,
    resource := resource_details() | null
}.

-doc """
The users who may do an action, and what allows each of them.

- `resource`: what the PDP decided about. It is an object such as `~"document:report-7"`, or a type
  such as `~"document:*"`.
- `tenant`: the key of the tenant that the PDP decided in.
- `users`: the key of each user, with the reasons why the user may do it.
""".
-type authorized_users() :: #{
    resource := binary(),
    tenant := binary(),
    users := #{binary() => [authorized_user()]}
}.

-doc """
One reason why a user may do it.

- `user`: the key of the user.
- `tenant`: the key of the tenant in which the user may do it.
- `resource`: where the user has the role. It is an object, or a tenant such as `~"__tenant:acme"`.
- `role`: a role on an object such as `~"document#editor"`, or in a tenant such as `~"editor"`. The
  cloud PDP writes the second as `~"__tenant#editor"`.

For an attribute-based rule, `resource` and `role` are the keys of the resource set and of the user
set.
""".
-type authorized_user() :: #{
    user := binary(),
    tenant := binary(),
    resource := binary(),
    role := binary()
}.

-doc """
A role assignment that the PDP container holds.

- `user`: the key of the user who has the role.
- `role`: the key of the role.
- `tenant`: the key of the tenant of the assignment.
- `resource_instance`: the object that the role is on, such as `~"document:report-7"`, or `null` for
  a role in the tenant.
""".
-type local_role_assignment() :: #{
    user := binary(),
    role := binary(),
    tenant := binary(),
    resource_instance := binary() | null
}.

-doc """
Starts a client and links it to the calling process. In an application, let a supervisor do this,
see `child_spec/1`.

```erlang
{ok, _} = permitio:start_link(#{name => my_permit, api_key => Key, pdp_timeout => 2_000}),
{ok, IsAllowed} = permitio:check(my_permit, UserId, ~"read", ~"document:report-7").
```

It checks all options, and uses no network. A wrong option gives an error of the kind
`invalid_config`. If the name is taken, it returns `{error, {already_started, Pid}}`.
""".
-spec start_link(options()) -> {ok, pid()} | {error, error() | {already_started, pid()}}.
start_link(Options) ->
    try permitio_config:read(Options) of
        {Settings, Endpoints, Name} ->
            maybe
                {ok, Client} ?= permitio_client:start_link(Settings, Endpoints, Name),
                lists:foreach(
                    fun(Text) -> permitio_call:report(Settings, warning, #{text => Text}) end,
                    permitio_config:warnings(Settings)
                ),
                {ok, Client}
            end
    catch
        throw:{invalid_argument, Text} ->
            {error, permitio_error:new(invalid_config, ~"start_link", Text)}
    end.

-doc """
Describes a client for a supervisor. The `id` is the option `name`, or `permitio` without one.

The options are checked when the supervisor starts the client. Reports of the supervisor do not show
them.
""".
-spec child_spec(options()) -> supervisor:child_spec().
child_spec(Options) when is_map(Options) ->
    Hidden = maps:map(
        fun
            (name, Name) -> Name;
            (_, Value) when is_function(Value) -> Value;
            (_, Value) -> permitio_hidden:wrap(Value)
        end,
        Options
    ),
    #{id => maps:get(name, Options, permitio), start => {permitio, start_link, [Hidden]}};
child_spec(Options) ->
    #{id => permitio, start => {permitio, start_link, [permitio_hidden:wrap(Options)]}}.

-doc """
Stops a client that no supervisor started. Under a supervisor, use `supervisor:terminate_child/2`.

It closes all connections. A call in progress returns an error of the kind `closed`, and so does
each later one. It returns `ok` too if the client was stopped before, and does nothing for a view.
""".
-spec stop(client()) -> ok.
stop(Client) ->
    case permitio_client:open(Client) of
        {ok, Client, _} ->
            try
                gen_server:stop(Client)
            catch
                exit:_ -> ok
            end;
        _ ->
            ok
    end.

-doc """
Returns a view whose calls have this time limit in milliseconds, each for itself.

```erlang
permitio_users:get(permitio:with_timeout(my_permit, 2000), ~"alice").
```

A wrong value is an error of the next call. More than 30 days count as 30 days.
""".
-spec with_timeout(client(), pos_integer()) -> client().
with_timeout(Client, Timeout) ->
    permitio_client:with(Client, #{timeout => Timeout}).

-doc "As `with_scope/3`, for calls that need only a project.".
-spec with_scope(client(), Project :: binary()) -> client().
with_scope(Client, Project) ->
    permitio_client:with(Client, #{scope => #{project => Project}}).

-doc """
Returns a view whose calls use this project and environment, as keys or IDs.

An API key of the organization or of a project needs this, or the option `scope`, for calls about
one environment. It changes no checks: the PDP decides for the environment of its own key.
""".
-spec with_scope(client(), Project :: binary(), Environment :: binary()) -> client().
with_scope(Client, Project, Environment) ->
    permitio_client:with(Client, #{scope => #{project => Project, environment => Environment}}).

-doc """
Returns a view whose changes wait until the PDP has them, so that the next check sees them.

```erlang
View = permitio:wait_for_sync(my_permit, {5000, fail}),
{ok, _} = permitio_users:create(View, #{key => ~"alice"}).
```

The client needs the option `facts_via_pdp`. The wait is added to the time limit of the call.

The docs of a function say if its change can wait. The view refuses the other calls for users,
tenants, role assignments, resource instances and relationship tuples.

All other calls work as without the view and do not wait, such as `check/4`,
`permitio_users:get_assigned_roles/2` and all calls for groups and user invites. After a change of a
group, the next check can still use the old data.
""".
-spec wait_for_sync(client(), sync_wait()) -> client().
wait_for_sync(Client, Wait) ->
    permitio_client:with(Client, #{wait_for_sync => Wait}).

-doc """
Returns the project and the environment that the calls of this client or view use.

They come from the view, else from the option `scope`, else from the API key. For the key, the
client asks the API once and keeps the answer.
""".
-spec get_scope(client()) -> {ok, scope()} | {error, error()}.
get_scope(Client) ->
    permitio_call:scope(Client).

-doc """
Opens every hidden value in a reply, or in a part of one.

```erlang
{ok, User} = permitio_users:get(Client, ~"alice"),
#{email := Email, attributes := Attributes} = permitio:reveal(User).
```

It opens functions without arguments in maps and lists at every depth, and leaves everything else as
it is, so a term without hidden values comes back unchanged.
""".
-spec reveal(term()) -> term().
reveal(Value) ->
    permitio_hidden:reveal(Value).

-doc """
Returns whether a user may do an action on a resource. `Action` is the key of an action of the
resource type.

```erlang
case permitio:check(my_permit, UserId, ~"read", ~"document:report-7") of
    {ok, true} -> serve();
    {ok, false} -> forbidden();
    {error, #{message := Message}} -> ?LOG_ERROR(~"no decision: ~ts", [Message]), forbidden()
end.
```

`{ok, false}` always means that the PDP denied it. Every failure is an error and never a decision,
so decide yourself what your application does without an answer. The cloud PDP does not evaluate
attribute-based rules, and does not say so.
""".
-spec check(client(), user(), Action :: binary(), resource()) ->
    {ok, boolean()} | {error, error()}.
check(Client, User, Action, Resource) ->
    check(Client, User, Action, Resource, #{}).

-doc """
As `check/4`, with a context that the policy can read.

```erlang
Alice = #{key => ~"alice", attributes => #{department => ~"finance"}},
Report = #{type => ~"document", key => ~"report-7", tenant => ~"acme"},
{ok, IsAllowed} = permitio:check(Client, Alice, ~"read", Report, #{context => #{ip => Ip}}).
```
""".
-spec check(client(), user(), Action :: binary(), resource(), context_options()) ->
    {ok, boolean()} | {error, error()}.
check(Client, User, Action, Resource, Options) ->
    ask(Client, ~"check", ~"/allowed", #{
        body => fun(Settings) ->
            permitio_decisions:check(
                Settings, one_check(User, Action, Resource, Options), ~"", one_tenant
            )
        end,
        secrets => fun(_) -> permitio_decisions:hidden_keys([User]) end,
        headers => fun permitio_decisions:tenant_header/1,
        reply => fun(Json, _) -> permitio_decisions:decision(~"allow", Json, ~"") end
    }).

-doc """
Makes several checks with one request, and returns one decision for each, in the same order.

```erlang
{ok, [MayRead, MayWrite]} = permitio:bulk_check(Client, [
    #{user => UserId, action => Action, resource => ~"document:report-7"}
 || Action <- [~"read", ~"write"]
]).
```

If one check is wrong, or one decision is missing in the reply, the whole call is an error. An empty
list gives `{ok, []}` without a request.

The PDP limits the size of a request and the time for it. Split a long list into several calls.
""".
-spec bulk_check(client(), [check()]) -> {ok, [boolean()]} | {error, error()}.
bulk_check(Client, []) ->
    permitio_call:nothing(Client, ~"bulk_check", fun() -> ok end);
bulk_check(Client, Checks) ->
    bulk(Client, Checks, #{
        body => fun(Settings) -> permitio_decisions:checks(Settings, Checks) end,
        secrets => fun(_) ->
            permitio_decisions:hidden_keys([User || #{user := User} <- Checks])
        end
    }).

-doc "As `filter_objects/5`, for objects that are resources themselves.".
-spec filter_objects(client(), user(), Action :: binary(), [Object]) ->
    {ok, [Object]} | {error, error()}
when
    Object :: resource().
filter_objects(Client, User, Action, Objects) ->
    filter_objects(Client, User, Action, Objects, #{}).

-doc """
Returns the objects that a user may do an action on, in the same order.

The option `resource` is a function that returns the resource of an object. Without it, each object
is a resource itself. The option `context` is the one of `t:context_options/0`, for all objects.

```erlang
ResourceOf = fun(#{id := Id}) -> #{type => ~"invoice", key => Id, tenant => ~"acme"} end,
{ok, Visible} = permitio:filter_objects(Client, UserId, ~"read", Invoices, #{
    resource => ResourceOf
}).
```

It makes one `bulk_check/2`, and its errors have that name. An empty list gives `{ok, []}` without a
request, and a wrong user, action or option is still an error.
""".
-spec filter_objects(client(), user(), Action :: binary(), [Object], Options) ->
    {ok, [Object]} | {error, error()}
when
    Options :: #{resource => fun((Object) -> resource()), context => map()}.
filter_objects(Client, User, Action, Objects, Options) ->
    Refuse = fun() ->
        ok = permitio_decisions:list(Objects, ~"the objects"),
        permitio_decisions:asker(User, Action, Options)
    end,
    case permitio_call:nothing(Client, ~"bulk_check", Refuse) of
        {ok, []} when Objects =/= [] ->
            %% The code of the caller runs outside of the call, so that its errors reach the caller.
            ResourceOf = maps:get(resource, Options, fun(Object) -> Object end),
            Resources = [ResourceOf(Object) || Object <- Objects],
            Body = fun(Settings) ->
                Asker = permitio_decisions:asker(User, Action, Options),
                permitio_decisions:filter(Settings, Asker, Resources)
            end,
            Secrets = fun(_) -> permitio_decisions:hidden_keys([User]) end,
            maybe
                {ok, Decisions} ?= bulk(Client, Objects, #{body => Body, secrets => Secrets}),
                {ok, [Object || {Object, true} <- lists:zip(Objects, Decisions)]}
            end;
        Result ->
            Result
    end.

-doc """
Returns the tenants in which a user may do an action on a resource.

The PDP decides for each tenant, so the tenant of the resource does not matter. The list can have
a tenant that the object is not in, because the PDP does not compare it with that of the stored
object.

Only the PDP container serves this call. `get_user_permissions/2` works with the cloud PDP too.
""".
-spec check_in_all_tenants(client(), user(), Action :: binary(), resource()) ->
    {ok, [tenant_details()]} | {error, error()}.
check_in_all_tenants(Client, User, Action, Resource) ->
    check_in_all_tenants(Client, User, Action, Resource, #{}).

-doc "As `check_in_all_tenants/4`, with a context that the policy can read.".
-spec check_in_all_tenants(client(), user(), Action :: binary(), resource(), context_options()) ->
    {ok, [tenant_details()]} | {error, error()}.
check_in_all_tenants(Client, User, Action, Resource, Options) ->
    ask(Client, ~"check_in_all_tenants", ~"/allowed/all-tenants", #{
        container_only => true,
        body => fun(Settings) ->
            permitio_decisions:check(
                Settings, one_check(User, Action, Resource, Options), ~"", all_tenants
            )
        end,
        secrets => fun(_) -> permitio_decisions:hidden_keys([User]) end,
        reply => fun(Json, _) -> permitio_decisions:allowed_tenants(Json) end
    }).

-doc """
Returns whether a user may send an HTTP request to a URL.

```erlang
Request = #{method => ~"GET", url => ~"https://app.example.com/documents/report-7"},
{ok, IsAllowed} = permitio:check_url(Client, UserId, Request, ~"acme").
```

`method` is the HTTP method, `url` the whole URL, and `Tenant` the key of the tenant to decide in.
The URL mapping rules of the environment decide which action and resource that is. The PDP denies a
URL without a rule. Only the PDP container serves this call.
""".
-spec check_url(client(), user(), Request, Tenant :: binary()) ->
    {ok, boolean()} | {error, error()}
when
    Request :: #{method := binary(), url := binary()}.
check_url(Client, User, Request, Tenant) ->
    check_url(Client, User, Request, Tenant, #{}).

-doc "As `check_url/4`, with a context that the policy can read.".
-spec check_url(client(), user(), Request, Tenant :: binary(), context_options()) ->
    {ok, boolean()} | {error, error()}
when
    Request :: #{method := binary(), url := binary()}.
check_url(Client, User, Request, Tenant, Options) ->
    ask(Client, ~"check_url", ~"/allowed_url", #{
        container_only => true,
        body => fun(Settings) ->
            permitio_decisions:url_check(Settings, {User, Request, Tenant}, Options)
        end,
        secrets => fun(_) -> permitio_decisions:hidden_keys([User]) end,
        headers => fun permitio_decisions:tenant_header/1,
        reply => fun(Json, _) -> permitio_decisions:decision(~"allow", Json, ~"") end
    }).

-doc """
Returns the tenants in which a user has a role.

The PDP leaves out a tenant in which the user is a member without a role, and does not count roles
on single objects.
""".
-spec get_user_tenants(client(), user()) -> {ok, [tenant_details()]} | {error, error()}.
get_user_tenants(Client, User) ->
    get_user_tenants(Client, User, #{}).

-doc "As `get_user_tenants/2`, with a context that the policy can read.".
-spec get_user_tenants(client(), user(), context_options()) ->
    {ok, [tenant_details()]} | {error, error()}.
get_user_tenants(Client, User, Options) ->
    ask(Client, ~"get_user_tenants", ~"/user-tenants", #{
        body => fun(Settings) -> permitio_decisions:tenants_query(Settings, User, Options) end,
        secrets => fun(_) -> permitio_decisions:hidden_keys([User]) end,
        reply => fun(Json, _) -> permitio_decisions:user_tenants(Json) end
    }).

-doc "Returns all permissions and roles of a user. See `get_user_permissions/3`.".
-spec get_user_permissions(client(), user()) ->
    {ok, #{Object :: binary() => object_permissions()}} | {error, error()}.
get_user_permissions(Client, User) ->
    get_user_permissions(Client, User, #{}).

-doc """
Returns the permissions and roles of a user, by object: `~"__tenant:acme"` for a tenant, and
`~"document:report-7"` for an object.

```erlang
{ok, Permissions} = permitio:get_user_permissions(Client, UserId, #{tenants => [~"acme"]}).
```

The option `tenants` narrows the result, and is not a permission check. Before you use an entry for
one tenant, compare the key of its `tenant`.

The PDP container includes what attribute-based rules allow only if the context has
`enable_abac_user_permissions` set to `true`, and only for the resource types of the query. Name
`~"__tenant"` there too, to keep what the roles in tenants allow. The cloud PDP never includes what
attribute-based rules allow.

Your own policy code cannot read the context here. If it makes an attribute from the context, a rule
on that attribute can decide otherwise than in `check/5`.
""".
-spec get_user_permissions(client(), user(), permissions_options()) ->
    {ok, #{Object :: binary() => object_permissions()}} | {error, error()}.
get_user_permissions(Client, User, Options) ->
    ask(Client, ~"get_user_permissions", ~"/user-permissions", #{
        body => fun(Settings) -> permitio_decisions:permissions_query(Settings, User, Options) end,
        secrets => fun(_) -> permitio_decisions:hidden_keys([User]) end,
        reply => fun(Json, _) -> permitio_decisions:permissions(Json) end
    }).

-doc """
Returns the users who may do an action on a resource. A user without a role that allows it is not in
the result.

The PDP container includes a user whom only an attribute-based rule allows if the context has
`enable_abac_authorized_users` set to `true`. The cloud PDP never includes such a user.

Your own policy code cannot read the context here. If it makes an attribute from the context, a rule
on that attribute can decide otherwise than in `check/5`.
""".
-spec get_authorized_users(client(), Action :: binary(), resource()) ->
    {ok, authorized_users()} | {error, error()}.
get_authorized_users(Client, Action, Resource) ->
    get_authorized_users(Client, Action, Resource, #{}).

-doc """
As `get_authorized_users/3`, with a context for the PDP, such as
`#{enable_abac_authorized_users => true}`. Attribute-based rules are decided without it, see
[Decisions](decisions.md#what-the-pdp-leaves-out).
""".
-spec get_authorized_users(client(), Action :: binary(), resource(), context_options()) ->
    {ok, authorized_users()} | {error, error()}.
get_authorized_users(Client, Action, Resource, Options) ->
    ask(Client, ~"get_authorized_users", ~"/authorized_users", #{
        body => fun(Settings) ->
            permitio_decisions:authorized_query(Settings, Action, Resource, Options)
        end,
        reply => fun(Json, _) -> permitio_decisions:authorized_users(Json) end
    }).

-doc "Returns the first page of the role assignments that the PDP container holds.".
-spec get_local_role_assignments(client()) ->
    {ok, permitio_pages:page(local_role_assignment())} | {error, error()}.
get_local_role_assignments(Client) ->
    get_local_role_assignments(Client, #{}).

-doc """
Returns one page of the role assignments that the PDP container holds.

They are not a decision: use `check/4` to allow something. Only the PDP container serves this call,
and it does not say how many role assignments there are.
""".
-spec get_local_role_assignments(client(), local_role_assignment_options()) ->
    {ok, permitio_pages:page(local_role_assignment())} | {error, error()}.
get_local_role_assignments(Client, Options) ->
    permitio_call:page(Client, local_role_assignments(Options)).

-doc "Returns all role assignments that the PDP container holds. See `m:permitio_pages`.".
-spec get_all_local_role_assignments(client()) ->
    permitio_pages:iterator(local_role_assignment()).
get_all_local_role_assignments(Client) ->
    get_all_local_role_assignments(Client, #{}).

-doc """
Returns the role assignments that `get_local_role_assignments/2` returns, from the page of the
options on. Only reading them sends requests, see `m:permitio_pages`.
""".
-spec get_all_local_role_assignments(client(), local_role_assignment_options()) ->
    permitio_pages:iterator(local_role_assignment()).
get_all_local_role_assignments(Client, Options) ->
    permitio_call:all(Client, local_role_assignments(Options)).

local_role_assignments(Options) ->
    Names = [user, role, tenant, resource, resource_instance],
    #{
        operation => ~"get_local_role_assignments",
        method => get,
        path => ~"/local/role_assignments",
        server => pdp,
        container_only => true,
        options => {[{Name, text} || Name <- Names], Options},
        reply => fun permitio_decisions:local_role_assignment/1
    }.

one_check(User, Action, Resource, Options) ->
    #{
        user => User,
        action => Action,
        resource => Resource,
        context => permitio_decisions:own(Options)
    }.

bulk(Client, Questions, More) ->
    ask(Client, ~"bulk_check", ~"/allowed/bulk", More#{
        reply => fun(Json, _) -> permitio_decisions:decisions(Json, length(Questions)) end
    }).

%% The PDP only reads for these calls, so a POST is safe to send again.
ask(Client, Operation, Path, More) ->
    permitio_call:run(Client, More#{
        operation => Operation, method => post, path => Path, server => pdp, resend => if_failed
    }).
