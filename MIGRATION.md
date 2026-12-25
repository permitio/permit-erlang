# Upgrade the Erlang SDK

Version 1.0.0 is the first release of this SDK, and its public API is new. This guide is for code
that was written before it, for the client in this repository with the application name `openapi`.
Each change has an ID that stays the same, such as `ERL-1-01`.

| Your application uses | Read |
| --- | --- |
| Modules with a name such as `openapi_users_api` | Everything up to [From raw HTTP calls](#from-raw-http-calls) |
| Requests to the Permit API or the PDP with an HTTP library | [Changes that the compiler does not report](#changes-that-the-compiler-does-not-report), [Setup](#setup) and [From raw HTTP calls](#from-raw-http-calls) |

An agent can apply this guide with the [migration skill][skill].

## Before you start

1. Run the application on Erlang/OTP 27.3.4 or later.
2. Make sure that a test covers each call to Permit: what it sends, what your code does with the
   result, and what happens if the call fails. Erlang reports a wrong module or function only when
   the line runs.
3. Read [the changes that the compiler does not report](#changes-that-the-compiler-does-not-report)
   first. Search your code for each of them.
4. Decide on the steps. The old and the new application share no name of a module, so a release can
   have both, and you can change one module of your application at a time.

The samples show the new code under "1.0:", with `Client` as the client of
[ERL-1-21](#erl-1-21-one-client). There, `~"alice"` is the same as `<<"alice">>`. This form is part
of Erlang since OTP 27.

From Elixir the names are the same: `permitio_users:get(Client, Key)` is
`:permitio_users.get(client, key)`. See [Elixir](README.md#elixir).

## Changes that the compiler does not report

### ERL-1-01: A call to an old module fails only when it runs

The modules with names that start with `openapi_` are not in 1.0. The compiler does not look into
other modules, so a call that is left over still compiles. When it runs, it raises `undef`.

Before:

```erlang
{ok, User, _Info} =
    openapi_users_api:get_user(ctx:background(), Project, Environment, <<"alice">>).
```

1.0:

```erlang
{ok, User} = permitio_users:get(Client, ~"alice").
```

When the old dependency is gone, let `rebar3 xref` look for such calls. It needs these checks in
`rebar.config`:

```erlang
{xref_checks, [undefined_function_calls, undefined_functions]}.
```

With Mix, `mix compile --force --warnings-as-errors` finds them. Neither tool sees a module or a
function whose name is in a variable or a configuration, or a fake of an old module in a test. So
search for the text `openapi_` too.

### ERL-1-02: Results have two elements

In 1.0 a call returns `ok`, `{ok, Value}` or `{error, Error}`. There is no third element with the
status and the headers. `Error` is a map of the type `t:permitio:error/0`.

A clause for a result with three elements still compiles, and it never matches. The result then goes
to the last clause, or the `case` raises `case_clause`. Look at each clause that takes everything,
such as `_ ->`, and at what it does. If it decides about access, it must not allow anything.

Before:

```erlang
case openapi_users_api:get_user(ctx:background(), Project, Environment, UserId) of
    {ok, User, _Info} -> {ok, User};
    {error, _Body, #{status := 404}} -> not_found;
    {error, _Body, #{status := Status}} -> {error, Status};
    {error, Reason} -> {error, Reason}
end.
```

1.0:

```erlang
case permitio_users:get(Client, UserId) of
    {ok, User} -> {ok, User};
    {error, #{kind := not_found}} -> not_found;
    {error, #{message := Message}} -> {error, Message}
end.
```

| Before | 1.0 |
| --- | --- |
| `{ok, Body, Info}` | `{ok, Value}`, or `ok` if there is nothing to return, as after a delete |
| `{error, Body, #{status := Status}}` | `{error, Error}` with the fields `kind` and `status`. What the body said is in `code`, `detail`, `fields` and `additional_info`. The last three are functions if `permitio_user_invites:approve/3` fails with status 400, see [ERL-1-06](#erl-1-06-personal-data-and-credentials-in-a-reply-are-functions). |
| `{error, invalid_json, Info}` | `{error, Error}` with the kind `unexpected_response` |
| `{error, invalid_path_segment}` | `{error, Error}` with the kind `invalid_argument` |
| `{error, Reason}` with a reason of `hackney` | `{error, Error}` with the kind `connection` or `timeout` |
| `{ok, Connection}` with the option `async` | None. A call returns when it has the reply. For other work at the same time, make the call in a process of its own. |
| An exception for a body that is not right | `{error, Error}` with the kind `invalid_argument` |
| `headers` in the third element | `request_id` and `retry_after` of an error |

Use `kind` and `code` in your code, and not the text of `message`. It can change.
[When a call fails](README.md#when-a-call-fails) describes every kind.

### ERL-1-03: A name that the SDK does not know is an error

In 1.0 these are errors of the kind `invalid_argument`, and nothing is sent:

- a field or an option with a name that the SDK does not know
- a name as a text, such as `<<"email">>` in place of `email`
- a filter of a list that is `null`, `undefined` or an empty list

The message names the place, such as `create_user: user has no field team`.

Before:

```erlang
User = openapi_user_create:encode(#{key => UserId, email => Email, team => Team}),
openapi_users_api:create_user(ctx:background(), Project, Environment, User).
```

1.0:

```erlang
{ok, _} = permitio_users:create(Client, #{
    key => UserId, email => Email, attributes => #{team => Team}
}).
```

Names inside `attributes` are free. For the fields of a request, see the type of the argument, such
as `t:permitio_models:user_create/0`. If you do not want to filter, leave the filter out of the map.

### ERL-1-04: One time limit for a call, and repeats

In 1.0 a call takes at most 30 seconds, with all of its attempts and the waits between them. Before
it returns an error, the client sends the request again up to 3 times:

- After status 429 it does this for every request except `permitio_api_keys:rotate_secret/2`.
- After status 500, 502, 503 or 504 or a lost connection it does so only if sending twice is safe.
  That includes reads, deletes and checks, `permitio_users:sync/2`, assigning a role and creating a
  relationship tuple. It excludes any other `create`, and an `update`.
- It never does this when the time is over.

Take out your own repeats, because they multiply with those of the client. If a server is down, a
call takes longer to return an error than one attempt does. Compare the limit with those around it:
a `gen_server:call/2` stops waiting after 5 seconds. Where a user waits for the answer, set a short
`pdp_timeout`.

Before:

```erlang
Options = #{hackney_opts => [{connect_timeout, 2000}, {recv_timeout, 3000}]},
openapi_users_api:get_user(ctx:background(), Project, Environment, UserId, Options).
```

1.0:

```erlang
{ok, Permit} = permitio:start_link(#{timeout => 10_000, pdp_timeout => 2_000, max_retries => 1}),
{ok, User} = permitio_users:get(permitio:with_timeout(Permit, 3_000), UserId).
```

`max_retries => 0` turns the repeats off. [The page about the HTTP
client](docs/http-client.md#sending-a-request-again) has the complete rules.

`permitio_users:sync/2` returns `created` in place of the status 201. If the reply to the first
request is lost, the next request finds the user, and `created` is `false` although this call
created the user. So do not use `created` for a step that must not be missed, such as a first role.
Keep a record of that step in your own data.

### ERL-1-05: The names in a reply are atoms, and a field without a value is `null`

In 1.0 a reply is a map with atoms as names, and it has all fields of its type. A field without a
value is `null`. So `maps:get(<<"description">>, Role, none)` always returns `none`, and
`is_map_key(description, Role)` is always true. Compare the value with `null`.

Two parts of a reply leave out a field without a value: a mapping rule of a proxy config, and the
`jwks` of an environment. Read their optional fields with a default, as in
`maps:get(priority, Rule, null)`.

Before:

```erlang
{ok, Role, _} = openapi_roles_api:get_role(ctx:background(), Project, Environment, <<"editor">>),
Name = maps:get(<<"name">>, Role),
Description = maps:get(<<"description">>, Role, <<"none">>).
```

1.0:

```erlang
{ok, #{name := Name, description := Stored}} = permitio_roles:get(Client, ~"editor"),
Description =
    case Stored of
        null -> ~"none";
        _ -> Stored
    end.
```

- The names inside `attributes`, `settings` and other free data stay binaries. So do the keys of a
  map of things, such as the `actions` of a resource.
- A field that the SDK does not know is not in the reply.
- Each time has a zone. The SDK adds `Z` where the API leaves it out. So do not compare a time
  with a stored text. Read both with `calendar:rfc3339_to_system_time(binary_to_list(Time))`.

These fields have another name, or are not there. Nothing reports code that reads the old name with
a default:

| Before | 1.0 |
| --- | --- |
| `extends` of a role | `extended_roles` |
| `when` of a derived role and of its rules | `settings`, inside `granted_to` of the role |
| `env` of an API key | `environment` |
| `env_id`, `org_id` of an audit log | `environment_id`, `organization_id` |
| `element_bearer_token` of a login to Permit Elements | `elements_token` |
| `reason` of an audit log | None |
| `autogenerated` of a condition set | None |
| `created_by_member` of an API key | None |
| `client_secret` of a PDP configuration | None |
| `members` of the statistics of an environment | None |
| `avp_policy_store_id` of an environment | None |
| `relationships` of a resource instance | None. `permitio_resource_instances:list_detailed/1` returns them. |
| `v1compat_name` and the others with this start | None |

If you make JSON from a reply, it has the names of 1.0 too. A browser or another program that reads
the names of the API then does not find them, so write that JSON yourself, field by field.

### ERL-1-06: Personal data and credentials in a reply are functions

In 1.0 the names, the email and the attributes of a user in a reply are functions without
arguments, so that no print and no log shows them. Other fields with personal data or credentials
are functions too, such as the `attributes` of a tenant, the `settings` of a project and the
`secret` of an API key. [Hidden values](README.md#hidden-values) lists all of them.

Call the function to read the value, or open a whole reply with `permitio:reveal/1`. Nothing reports
code that uses the function as if it was the value: `Email =:= ~"alice@example.com"` is always
false. A field without a value is `null`, and not a function.

Before:

```erlang
Email = maps:get(<<"email">>, User),
Level = maps:get(<<"level">>, maps:get(<<"attributes">>, User), 0).
```

1.0:

```erlang
#{email := Email, attributes := Attributes} = permitio:reveal(User),
Level = maps:get(~"level", Attributes, 0).
```

- Open a reply before you turn it into JSON, store it, or send it to another node.
- A hidden value can go into a request as it is, also as the user of a check:
  `permitio:check(Client, Email, ~"read", ~"document")`.

### ERL-1-07: `null` in an update clears the field

In 1.0 an update tells these apart:

| In the map | Does |
| --- | --- |
| `email => ~"alice@example.com"` | Sets the email |
| `email => null` | Clears the email |
| No `email` | Keeps the email |
| `email => undefined`, or `nil` from Elixir | It is an error, and nothing is sent. |

`null` is also an error for a field that can't be cleared, and for most fields of a create. If a
value may be missing, leave its name out of the map.

Before:

```erlang
Changes = openapi_user_update:encode(#{first_name => <<"Alice">>, last_name => LastName}),
openapi_users_api:update_user(ctx:background(), Project, Environment, UserId, Changes).
```

1.0:

```erlang
IsSet = fun(_Name, Value) -> Value =/= undefined end,
Changes = maps:filter(IsSet, #{first_name => ~"Alice", last_name => LastName}),
{ok, _} = permitio_users:update(Client, UserId, Changes).
```

### ERL-1-08: The client reads three environment variables

| Variable | Used if this option is not given |
| --- | --- |
| `PERMIT_API_KEY` | `api_key` |
| `PERMIT_PDP_URL` | `pdp_url` |
| `PERMIT_API_URL` | `api_url` |

Check that these variables hold the right values where the application runs. An empty variable
counts as not set.

The settings of the application `openapi` are not read, also not those in `sys.config`. The
application `permitio` has no settings of its own there. Pass them to the client as options.

Before:

```erlang
application:set_env(openapi, config, #{
    host => <<"https://api.permit.io">>,
    auth => #{'HTTPBearer' => Key},
    api_key_prefix => #{<<"Authorization">> => <<"Bearer">>}
}).
```

1.0:

```erlang
{ok, Permit} = permitio:start_link(#{api_key => Key, pdp_url => ~"http://localhost:7766"}).
```

### ERL-1-09: A list is one page, with 30 items by default

In 1.0 `list` returns a map with `items`, `total_count` and `page_count`. It has at most 30 items if
you don't say `per_page`. To read every item, use `all`, which returns an iterator for
`permitio_pages`. Each page of it is a call that can fail.

Before:

```erlang
{ok, Roles, _} = openapi_roles_api:list_roles(ctx:background(), Project, Environment, #{
    params => #{page => 1, per_page => 100}
}),
Keys = [maps:get(<<"key">>, Role) || Role <- Roles].
```

1.0:

```erlang
{ok, #{items := Roles}} = permitio_roles:list(Client, #{page => 1, per_page => 100}),
Keys = [Key || #{key := Key} <- Roles],
{ok, AllRoles} = permitio_pages:to_list(permitio_roles:all(Client)).
```

| Before | 1.0 |
| --- | --- |
| A list, such as from `list_roles` | `items` of the page. `Page =:= []` is never true. |
| `data` of the reply, such as from `list_users` | `items` of the page |
| `total_count`, `page_count` | The same names. They are `null` for a list whose reply has no counts. For tenants, roles, resources, condition sets and role assignments, ask for them with `include_total_count => true`. |
| A loop that counts up `page` | `permitio_pages:fold/3`, `permitio_pages:to_list/1` or `permitio_pages:next/1` with an iterator |

An iterator reads until a page is empty, so it sends one request more than there are pages. A fake
server in a test has to answer `page=2` with an empty list. See [Lists](README.md#lists).

### ERL-1-10: A repeated delete succeeds when the object is gone

If a request to delete one object ends without a clear answer, the client sends it again, see
[ERL-1-04](#erl-1-04-one-time-limit-for-a-call-and-repeats). If the next attempt finds no such
object, the call returns `ok`, because the first one can have deleted it. It also returns `ok` then
if the key was wrong, because the client can't tell the difference.

Without such an earlier attempt, a delete of an object that does not exist is an error of the kind
`not_found`. A removal that names several things, such as `permitio_users:unassign_role/3` and
`permitio_role_assignments:unassign/2`, gives this error in both cases. Code that tries a failed
removal again later has to take the error as done.

Before:

```erlang
case openapi_users_api:delete_user(ctx:background(), Project, Environment, UserId) of
    {ok, _, _} -> ok;
    {error, _, #{status := 404}} -> ok;
    {error, _, #{status := Status}} -> {error, Status};
    {error, Reason} -> {error, Reason}
end.
```

1.0:

```erlang
case permitio_users:delete(Client, UserId) of
    ok -> ok;
    {error, #{kind := not_found}} -> ok;
    {error, #{message := Message}} -> {error, Message}
end.
```

### ERL-1-11: Redirects and proxies

In 1.0 a redirect is an error of the kind `unexpected_response`, and the client does not follow it.
Use the final address as `api_url` and as `pdp_url`.

The client uses a proxy only if an option names one. It does not read environment variables such as
`https_proxy`, and it does not support a proxy that needs a login. See
[Proxies](docs/http-client.md#proxies).

Before:

```erlang
Options = #{hackney_opts => [{proxy, <<"http://proxy.example.com:3128">>}]},
openapi_users_api:get_user(ctx:background(), Project, Environment, UserId, Options).
```

1.0:

```erlang
{ok, Permit} = permitio:start_link(#{
    api_key => Key, api_proxy => ~"http://proxy.example.com:3128"
}).
```

### ERL-1-12: A text is a binary in UTF-8, and some keys are refused

In 1.0 these values are errors of the kind `invalid_argument`, and nothing is sent:

| Value | What to write |
| --- | --- |
| A string or an atom as a text, such as `"alice"` | `~"alice"`. For a variable, use `unicode:characters_to_binary/1` or `atom_to_binary/1`. |
| A binary that is not UTF-8, such as `<<"Zoë">>` | `~"Zoë"` or `<<"Zoë"/utf8>>` |
| A key that is blank, `.` or `..` | A key that names an object. Check values that come from a request before you use them. |
| A blank tenant or resource instance of a role or an invite | The key or ID of the object. Leave the field out only if the role is meant for the whole tenant. |
| A blank text as a filter of a list. Only the `role` of users can be empty, which finds those without a role. | Leave the filter out to get all |
| A `resource_id` of a condition set without the type `~"resourceset"` | `type => ~"resourceset"`, or no `resource_id` for a user set |
| A blank credential of a proxy config | The credential |
| A key with a slash, where the call has it in its URL, as `permitio_users:get/2` does | The ID of the object |

**Attributes are different.** There a string is a list of numbers, and nothing reports it:
`#{city => "Oslo"}` sends `[79,115,108,111]`. Write `#{city => ~"Oslo"}`.

Before:

```erlang
User = openapi_user_create:encode(#{key => <<"zoe">>, first_name => <<"Zoë"/utf8>>}),
openapi_users_api:create_user(ctx:background(), Project, Environment, User).
```

1.0:

```erlang
{ok, _} = permitio_users:create(Client, #{key => ~"zoe", first_name => ~"Zoë"}).
```

## Setup

### ERL-1-20: Install

1.0 needs Erlang/OTP 27.3.4 or later. The package and its application are both called `permitio`. It
brings no other package.

Before:

```erlang
{deps, [
    {openapi, {git, "https://github.com/permitio/permit-erlang.git", {ref, "COMMIT_SHA"}}}
]}.
```

1.0:

```erlang
{deps, [{permitio, "~> 1.0"}]}.
```

1. Add the package to `rebar.config`, or to `mix.exs` as `{:permitio, "~> 1.0"}`.
2. Add `permitio` to `applications` in the `.app.src` file of your application.
3. After the last call to an old module is gone, take `openapi` out of both.
4. The client brought `hackney`, `jsx` and `ctx` before. If your own code uses one of them, name it
   in your own `deps` and `applications`. For JSON, Erlang has the module `json` since OTP 27.

A Git dependency on a commit stays as it is. With the branch `main` in place of a commit, an upgrade
of the dependencies gets the new version, which has no application `openapi`.

### ERL-1-21: One client

In 1.0 the client is a process. Start it once, in a supervisor of your application, before the
children that use it. Each call has the client as its first argument, in place of the context.

Before:

```erlang
Config = #{
    host => <<"https://api.permit.io">>,
    auth => #{'HTTPBearer' => Key},
    api_key_prefix => #{<<"Authorization">> => <<"Bearer">>}
},
{ok, User, _} = openapi_users_api:get_user(
    ctx:background(), Project, Environment, UserId, #{cfg => Config}
).
```

1.0:

```erlang
init([]) ->
    {ok, {#{strategy => one_for_one}, [
        permitio:child_spec(#{name => my_permit, pdp_url => ~"http://pdp:7766"})
    ]}}.
```

The API key comes from the environment variable `PERMIT_API_KEY` here. Every process can then use
the client by its name:

```erlang
{ok, User} = permitio_users:get(my_permit, UserId).
```

The client holds the settings and the connections. A call runs in the process that makes it. In a
script, use `permitio:start_link/1`, which returns the client. If no client has this name, a call
returns an error of the kind `closed`.

| Before | 1.0 |
| --- | --- |
| `ctx:background()` | The client |
| A deadline in the context | `permitio:with_timeout(Client, 2_000)`, as the client of a call |
| `host` | `api_url`. Leave it out for `https://api.permit.io`. |
| `auth => #{'HTTPBearer' => Key}` | `api_key`, a binary, a string, or a function that returns one |
| `api_key_prefix` | None. The client adds the word `Bearer`. |
| `cfg` for one call | Another client, with its own name |
| `connect_timeout`, `recv_timeout` in `hackney_opts` | `timeout`, `api_timeout` and `pdp_timeout`, see [ERL-1-04](#erl-1-04-one-time-limit-for-a-call-and-repeats) |
| `ssl_options` with `cacertfile` | `ca_file`. It takes the place of the certificates of the system, for the PDP and for the Permit API. |
| `ssl_options` with `verify_none` | None. The client always checks the certificate. |
| `proxy` | `api_proxy` and `pdp_proxy`, see [ERL-1-11](#erl-1-11-redirects-and-proxies) |
| `pool` | None. Each call in progress has a connection of its own, and there is no limit for their number. |

### ERL-1-22: Project and environment

In 1.0 the client looks up the project and the environment of the API key by itself, and no call
takes them as its first arguments. With the option `scope` it does not have to ask.

Before:

```erlang
{ok, Scope, _} = openapi_api_keys_api:get_api_key_scope(ctx:background()),
#{<<"project_id">> := Project, <<"environment_id">> := Environment} = Scope,
{ok, User, _} = openapi_users_api:get_user(ctx:background(), Project, Environment, UserId),
{ok, InStaging, _} = openapi_users_api:get_user(ctx:background(), Project, <<"staging">>, UserId).
```

1.0:

```erlang
{ok, User} = permitio_users:get(Client, UserId),
Staging = permitio:with_scope(Client, ~"my-project", ~"staging"),
{ok, InStaging} = permitio_users:get(Staging, UserId).
```

- The API key of a project or of an organization has no environment. Name it with `scope` or
  `permitio:with_scope/3`.
- `permitio:get_scope/1` returns the project and the environment, as `project` and `environment`. It
  has no organization. Other replies have it, such as `organization_id` of a user.
- `permitio:with_scope/3` is only for calls to the Permit API. A check always uses the data of the
  environment that the PDP holds.
- The calls about projects and environments still name them: `permitio_projects`,
  `permitio_environments` and `permitio_api_keys:get_environment_key/3`.

## Calls and models

### ERL-1-23: The functions and their new names

A function of 1.0 has its arguments in this order:

1. the client
2. the keys or IDs, without the project and the environment
3. the body
4. for a list, a map of options, which can be left out

Before:

```erlang
Ctx = ctx:background(),
Role = openapi_user_role_create:encode(#{role => <<"viewer">>, tenant => <<"acme">>}),
openapi_users_api:assign_role_to_user(Ctx, Project, Environment, UserId, Role),
openapi_role_assignments_api:list_role_assignments(Ctx, Project, Environment, #{
    params => #{user => UserId, per_page => 50}
}).
```

1.0:

```erlang
{ok, _} = permitio_users:assign_role(Client, UserId, #{role => ~"viewer", tenant => ~"acme"}),
{ok, #{items := Assignments}} =
    permitio_role_assignments:list(Client, #{user => UserId, per_page => 50}).
```

These arguments and results are not the same as before:

| Before | 1.0 |
| --- | --- |
| `#{params => #{search => Text}}` as the last argument | `#{search => Text}` as the last argument |
| `#{cfg => Config, hackney_opts => Options}` | None, see [ERL-1-21](#erl-1-21-one-client) |
| `replace_user(Ctx, Project, Environment, <<"alice">>, User)` | `permitio_users:sync(Client, User)`, which takes the key from the map. It returns a map with `user` and `created`. For `created`, see [ERL-1-04](#erl-1-04-one-time-limit-for-a-call-and-repeats). |
| `unassign_role_from_user` returns the user | `permitio_users:unassign_role/3` returns `ok` |
| `assign_set_permissions` returns a list of rules | `permitio_condition_set_rules:create/2` also returns a list, and not a page. It can be empty. |
| `elements_login_as(Ctx, Input)` with `user_id` and `tenant_id` | `permitio_elements:login_as(Client, User, Tenant)`. The `redirect_url` of the result is a function, see [ERL-1-06](#erl-1-06-personal-data-and-credentials-in-a-reply-are-functions). |
| `#{permissions => Permissions}` for a role | The list alone: `permitio_roles:assign_permissions(Client, Role, [~"document:read"])` |
| `resource_id` in the `params` of a user attribute | None |

The table has all functions with a successor. The number of arguments is that of the short form. The
form with a map of options had one more. In 1.0, each `list` has a second form with a map of
options, and an `all` with the same arguments, see
[ERL-1-09](#erl-1-09-a-list-is-one-page-with-30-items-by-default).

| Before | 1.0 |
| --- | --- |
| `openapi_api_keys_api:create_api_key/2` | `permitio_api_keys:create/2` |
| `openapi_api_keys_api:delete_api_key/2` | `permitio_api_keys:delete/2` |
| `openapi_api_keys_api:get_api_key/2` | `permitio_api_keys:get/2` |
| `openapi_api_keys_api:get_api_key_scope/1` | `permitio:get_scope/1` |
| `openapi_api_keys_api:get_environment_api_key/3` | `permitio_api_keys:get_environment_key/3` |
| `openapi_api_keys_api:list_api_keys/1` | `permitio_api_keys:list/1` |
| `openapi_audit_logs_api:get_detailed_audit_log/4` | `permitio_audit_logs:get/2` |
| `openapi_audit_logs_api:list_audit_logs/3` | `permitio_audit_logs:list/1` |
| `openapi_authentication_api:elements_login_as/2` | `permitio_elements:login_as/3` |
| `openapi_condition_set_rules_api:assign_set_permissions/4` | `permitio_condition_set_rules:create/2` |
| `openapi_condition_set_rules_api:list_set_permissions/3` | `permitio_condition_set_rules:list/1` |
| `openapi_condition_set_rules_api:unassign_set_permissions/4` | `permitio_condition_set_rules:delete/2` |
| `openapi_condition_sets_api:create_condition_set/4` | `permitio_condition_sets:create/2` |
| `openapi_condition_sets_api:delete_condition_set/4` | `permitio_condition_sets:delete/2` |
| `openapi_condition_sets_api:get_condition_set/4` | `permitio_condition_sets:get/2` |
| `openapi_condition_sets_api:list_condition_sets/3` | `permitio_condition_sets:list/1` |
| `openapi_condition_sets_api:update_condition_set/5` | `permitio_condition_sets:update/3` |
| `openapi_elements_configs_api:create_elements_config/4` | `permitio_elements_configs:create/2` |
| `openapi_elements_configs_api:delete_elements_config/4` | `permitio_elements_configs:delete/2` |
| `openapi_elements_configs_api:get_elements_config/4` | `permitio_elements_configs:get/2` |
| `openapi_elements_configs_api:list_elements_configs/3` | `permitio_elements_configs:list/1` |
| `openapi_elements_configs_api:update_elements_config/5` | `permitio_elements_configs:update/3` |
| `openapi_environments_api:create_environment/3` | `permitio_environments:create/3` |
| `openapi_environments_api:delete_environment/3` | `permitio_environments:delete/3` |
| `openapi_environments_api:get_environment/3` | `permitio_environments:get/3` |
| `openapi_environments_api:list_environments/2` | `permitio_environments:list/2` |
| `openapi_environments_api:stats_environments/3` | `permitio_environments:stats/3` |
| `openapi_environments_api:update_environment/4` | `permitio_environments:update/4` |
| `openapi_policy_decision_points_api:list_pdp_configs/3` | `permitio_pdps:list/1` |
| `openapi_projects_api:create_project/2` | `permitio_projects:create/2` |
| `openapi_projects_api:delete_project/2` | `permitio_projects:delete/2` |
| `openapi_projects_api:get_project/2` | `permitio_projects:get/2` |
| `openapi_projects_api:list_projects/1` | `permitio_projects:list/1` |
| `openapi_projects_api:update_project/3` | `permitio_projects:update/3` |
| `openapi_resource_actions_api:create_resource_action/5` | `permitio_resource_actions:create/3` |
| `openapi_resource_actions_api:delete_resource_action/5` | `permitio_resource_actions:delete/3` |
| `openapi_resource_actions_api:get_resource_action/5` | `permitio_resource_actions:get/3` |
| `openapi_resource_actions_api:list_resource_actions/4` | `permitio_resource_actions:list/2` |
| `openapi_resource_actions_api:update_resource_action/6` | `permitio_resource_actions:update/4` |
| `openapi_resource_attributes_api:create_resource_attribute/5` | `permitio_resource_attributes:create/3` |
| `openapi_resource_attributes_api:delete_resource_attribute/5` | `permitio_resource_attributes:delete/3` |
| `openapi_resource_attributes_api:get_resource_attribute/5` | `permitio_resource_attributes:get/3` |
| `openapi_resource_attributes_api:list_resource_attributes/4` | `permitio_resource_attributes:list/2` |
| `openapi_resource_attributes_api:update_resource_attribute/6` | `permitio_resource_attributes:update/4` |
| `openapi_resource_instances_api:create_resource_instance/4` | `permitio_resource_instances:create/2` |
| `openapi_resource_instances_api:delete_resource_instance/4` | `permitio_resource_instances:delete/2` |
| `openapi_resource_instances_api:get_resource_instance/4` | `permitio_resource_instances:get/2` |
| `openapi_resource_instances_api:list_resource_instances/3` | `permitio_resource_instances:list/1` |
| `openapi_resource_instances_api:update_resource_instance/5` | `permitio_resource_instances:update/3` |
| `openapi_resource_roles_api:assign_permissions_to_resource_role/6` | `permitio_resource_roles:assign_permissions/4` |
| `openapi_resource_roles_api:create_resource_role/5` | `permitio_resource_roles:create/3` |
| `openapi_resource_roles_api:delete_resource_role/5` | `permitio_resource_roles:delete/3` |
| `openapi_resource_roles_api:get_resource_role/5` | `permitio_resource_roles:get/3` |
| `openapi_resource_roles_api:list_resource_roles/4` | `permitio_resource_roles:list/2` |
| `openapi_resource_roles_api:remove_permissions_from_resource_role/6` | `permitio_resource_roles:remove_permissions/4` |
| `openapi_resource_roles_api:update_resource_role/6` | `permitio_resource_roles:update/4` |
| `openapi_resources_api:create_resource/4` | `permitio_resources:create/2` |
| `openapi_resources_api:delete_resource/4` | `permitio_resources:delete/2` |
| `openapi_resources_api:get_resource/4` | `permitio_resources:get/2` |
| `openapi_resources_api:list_resources/3` | `permitio_resources:list/1` |
| `openapi_resources_api:replace_resource/5` | `permitio_resources:replace/3` |
| `openapi_resources_api:update_resource/5` | `permitio_resources:update/3` |
| `openapi_role_assignments_api:assign_role/4` | `permitio_role_assignments:assign/2` |
| `openapi_role_assignments_api:list_role_assignments/3` | `permitio_role_assignments:list/1` |
| `openapi_role_assignments_api:unassign_role/4` | `permitio_role_assignments:unassign/2` |
| `openapi_roles_api:assign_permissions_to_role/5` | `permitio_roles:assign_permissions/3` |
| `openapi_roles_api:create_role/4` | `permitio_roles:create/2` |
| `openapi_roles_api:delete_role/4` | `permitio_roles:delete/2` |
| `openapi_roles_api:get_role/4` | `permitio_roles:get/2` |
| `openapi_roles_api:list_roles/3` | `permitio_roles:list/1` |
| `openapi_roles_api:remove_permissions_from_role/5` | `permitio_roles:remove_permissions/3` |
| `openapi_roles_api:update_role/5` | `permitio_roles:update/3` |
| `openapi_tenants_api:create_tenant/4` | `permitio_tenants:create/2` |
| `openapi_tenants_api:delete_tenant/4` | `permitio_tenants:delete/2` |
| `openapi_tenants_api:delete_tenant_user/5` | `permitio_tenants:remove_user/3` |
| `openapi_tenants_api:get_tenant/4` | `permitio_tenants:get/2` |
| `openapi_tenants_api:list_tenant_users/4` | `permitio_tenants:list_tenant_users/2` |
| `openapi_tenants_api:list_tenants/3` | `permitio_tenants:list/1` |
| `openapi_tenants_api:update_tenant/5` | `permitio_tenants:update/3` |
| `openapi_user_attributes_api:create_user_attribute/4` | `permitio_user_attributes:create/2` |
| `openapi_user_attributes_api:delete_user_attribute/4` | `permitio_user_attributes:delete/2` |
| `openapi_user_attributes_api:get_user_attribute/4` | `permitio_user_attributes:get/2` |
| `openapi_user_attributes_api:list_user_attributes/3` | `permitio_user_attributes:list/1` |
| `openapi_user_attributes_api:update_user_attribute/5` | `permitio_user_attributes:update/3` |
| `openapi_users_api:assign_role_to_user/5` | `permitio_users:assign_role/3` |
| `openapi_users_api:create_user/4` | `permitio_users:create/2` |
| `openapi_users_api:delete_user/4` | `permitio_users:delete/2` |
| `openapi_users_api:get_user/4` | `permitio_users:get/2` |
| `openapi_users_api:list_users/3` | `permitio_users:list/1` |
| `openapi_users_api:replace_user/5` | `permitio_users:sync/2` |
| `openapi_users_api:unassign_role_from_user/5` | `permitio_users:unassign_role/3` |
| `openapi_users_api:update_user/5` | `permitio_users:update/3` |

### ERL-1-24: Five functions have their IDs in another order

Most old functions have the project, the environment and then the other IDs. These five do not. Look
at the position when you take the project and the environment out. All of them are binaries, so
nothing reports a mistake, and a list is empty if no tenant has the key.

| Before | 1.0 |
| --- | --- |
| `list_tenant_users(Ctx, Project, Tenant, Environment)` | `permitio_tenants:list_tenant_users(Client, Tenant)` |
| `delete_elements_config(Ctx, Config, Project, Environment)` | `permitio_elements_configs:delete(Client, Config)` |
| `update_elements_config(Ctx, Config, Project, Environment, Update)` | `permitio_elements_configs:update(Client, Config, Update)` |
| `update_elements_type_permissions(Ctx, Type, Project, Environment, Update)` | None, see [ERL-1-27](#erl-1-27-functions-without-a-replacement) |
| `set_config_active(Ctx, Config, Project, Environment)` | None, see [ERL-1-27](#erl-1-27-functions-without-a-replacement) |

Before:

```erlang
{ok, #{<<"data">> := Users}, _} =
    openapi_tenants_api:list_tenant_users(ctx:background(), Project, <<"acme">>, Environment).
```

1.0:

```erlang
{ok, #{items := Users}} = permitio_tenants:list_tenant_users(Client, ~"acme").
```

### ERL-1-25: Models are maps, without `encode/1`

In 1.0 you pass a map to the function. The module of each model with its function `encode/1` is not
there any more, and neither is `openapi_utils`. `permitio_models` has all types.

Before:

```erlang
Resource = openapi_resource_create:encode(#{
    key => <<"document">>, name => <<"Document">>, actions => #{read => #{}, write => #{}}
}),
openapi_resources_api:create_resource(ctx:background(), Project, Environment, Resource).
```

1.0:

```erlang
{ok, _} = permitio_resources:create(Client, #{
    key => ~"document", name => ~"Document", actions => #{read => #{}, write => #{}}
}).
```

- A value from a fixed list, such as the type of a condition set, is a text: `~"userset"`.
- In a request for a role, `extends` is `extended_roles` now, and `when` inside `granted_to` is
  `settings`.
- A new resource instance needs the field `tenant`.
- A webhook in an update of an Elements configuration needs the field `url`.
- A role on a resource instance does not need the field `tenant`. Name the `resource_instance`.

The type of `openapi_user_create` is `t:permitio_models:user_create/0`, and so on. These have
another name:

| Before | 1.0 |
| --- | --- |
| `openapi_audit_log` | `t:permitio_models:audit_log_read/0` |
| `openapi_detailed_audit_log` | `t:permitio_models:audit_log_detailed_read/0` |
| `openapi_embedded_login_request_output` | `t:permitio_models:elements_login/0` |
| `openapi_environment_stats` | `t:permitio_models:environment_with_statistics/0` |
| `openapi_statistics` | `t:permitio_models:environment_statistics/0` |
| `openapi_webhook_create` | `t:permitio_models:webhook_create_with_elements/0` |
| `openapi_paginated_result_user_read_` and the others with this start | `t:permitio_pages:page/1` |

## Calls without a replacement

### ERL-1-27: Functions without a replacement

1.0 has the calls that an application needs at run time and to manage its policy. These functions
have no successor in it:

| Before | What to do |
| --- | --- |
| `openapi_authentication_api`: `dev_login/2`, `login/1`, `login_elements/2`, `logout_get/1`, `logout_post/1`, `me/1`, `switch_organization/2` | These are for the session of a browser. To log a user in to Permit Elements, use `permitio_elements:login_as/3`. |
| `openapi_users_elements_data_api`: `elements_assign_role_to_user/6`, `elements_create_user/5`, `elements_delete_user/5`, `elements_list_roles/4`, `elements_list_users/4`, `elements_unassign_role_from_user/6` | These are for the session of a Permit Element. Use `permitio_users`, `permitio_roles` and `permitio_role_assignments` on your server. |
| `openapi_audit_elements_data_api`: `elements_list_audit_logs/4` | The same. Use `permitio_audit_logs`. |
| `openapi_users_elements_data_api`: `set_config_active/4` | Use the dashboard. |
| `openapi_elements_configs_api`: `get_elements_config_runtime/4`, `get_elements_type_config/4`, `update_elements_type_permissions/5` | Use `permitio_elements_configs`. |
| `openapi_roles_api`: `add_parent_role/5`, `remove_parent_role/5` | Set `extended_roles` with `permitio_roles:update/3`. |
| `openapi_resource_roles_api`: `add_parent_resource_role/6`, `remove_parent_resource_role/6` | Set `extended_roles` with `permitio_resource_roles:update/4`. |
| `openapi_decision_logs_api`: `list_pdp_decision_logs/4` | Read `permitio_audit_logs`. |
| `openapi_decision_logs_ingress_api`: `insert_opa_decision_logs/2` | None. The PDP sends its decisions by itself. |
| `openapi_members_api`: `delete_organization_member/2`, `get_authenticated_member/1`, `get_organization_member/2`, `list_organization_members/1`, `update_organization_member/3` | Use the dashboard. The [documentation][docs] describes the REST API. |
| `openapi_organizations_api`: `cancel_invite/3`, `create_organization/2`, `delete_organization/2`, `get_active_organization/1`, `get_organization/2`, `invite_members_to_organization/3`, `list_organization_invites/2`, `list_organizations/1`, `update_organization/3` | The same |
| `openapi_policy_git_repositories_api`: `activate_policy_repo/3`, `create_policy_repo/3`, `delete_policy_repo/3`, `disable_active_policy_repo/2`, `get_active_policy_repo/2`, `get_policy_repo/3`, `list_policy_repos/2` | The same |
| `openapi_policy_decision_points_api`: `get_authenticating_pdp_config_values/2`, `get_authenticating_pdp_config_values_legacy/1`, `get_pdp_config_values/4`, `rotate_pdp_api_key/4` | Use the dashboard. |
| `openapi_opal_data_api`: `get_all_data/4`, `get_data_for_role/5`, `get_data_for_set_rule/6`, `get_data_for_user/5` | None. The PDP reads this data, and an application does not need it. |
| `openapi_policy_api`: `get_opal_data_sources/1`, `get_opal_data_sources_opal_data_config_get/1` | The same |
| `openapi_default_api`: `dummy/1`, `dummy_db/1`, `get_organization_v2_stress_db_organization_get/1`, `get_organization_with_authn/1`, `get_organization_with_authz/1` | None |
| `openapi_instructions_api`: `list_language_instructions/3` | None |

Before:

```erlang
openapi_roles_api:add_parent_role(
    ctx:background(), Project, Environment, <<"editor">>, <<"viewer">>
).
```

1.0:

```erlang
{ok, _} = permitio_roles:update(Client, ~"editor", #{extended_roles => [~"viewer"]}).
```

The list replaces the stored one, so name every role that the role extends.

## From raw HTTP calls

### ERL-1-26: Routes and their functions

If your application sends requests with `hackney`, `httpc` or another HTTP library, replace them
one by one. The client adds the headers, finds the project and the environment, and reads the
reply. Read also [the changes that the compiler does not
report](#changes-that-the-compiler-does-not-report), because they describe how the client behaves.

Before:

```erlang
Body = jsx:encode(#{
    user => #{key => UserId},
    action => <<"read">>,
    resource => #{type => <<"document">>, key => ReportId, tenant => <<"acme">>}
}),
Headers = [
    {<<"Authorization">>, <<"Bearer ", Key/binary>>},
    {<<"Content-Type">>, <<"application/json">>}
],
IsAllowed =
    case hackney:request(post, <<"http://localhost:7766/allowed">>, Headers, Body, []) of
        {ok, 200, _, Reply} -> maps:get(<<"allow">>, jsx:decode(Reply, [return_maps]));
        _ -> false
    end.
```

1.0:

```erlang
Report = #{type => ~"document", key => ReportId, tenant => ~"acme"},
IsAllowed =
    case permitio:check(Client, UserId, ~"read", Report) of
        {ok, Decision} -> Decision;
        {error, #{message := Message}} -> ?LOG_ERROR(~"no decision: ~ts", [Message]), false
    end.
```

- `{ok, false}` always means that the PDP denied the action. `{ok, _}` matches it too, so match
  `{ok, true}` where your code goes on only if the action is allowed.
- A resource without a tenant is checked in the tenant `default`. The client also puts the tenant
  into the context of the resource, where your own policy code can read it as
  `input.resource.context.tenant`. With the option `default_tenant => none`, a check without a
  tenant is an error, so you find the calls that name none.

[Decisions](docs/decisions.md) describes what each check sends and accepts.

The calls to the PDP:

| Route | 1.0 |
| --- | --- |
| `POST /allowed` | `permitio:check` |
| `POST /allowed/bulk` | `permitio:bulk_check` or `permitio:filter_objects` |
| `POST /allowed/all-tenants` | `permitio:check_in_all_tenants` |
| `POST /allowed_url` | `permitio:check_url` |
| `POST /user-permissions` | `permitio:get_user_permissions` |
| `POST /user-tenants` | `permitio:get_user_tenants` |
| `POST /authorized_users` | `permitio:get_authorized_users` |
| `GET /local/role_assignments` | `permitio:get_local_role_assignments` or `permitio:get_all_local_role_assignments` |
| `GET /.well-known/authzen-configuration` | `permitio_authzen:metadata` |
| `/access/v1/*` | `permitio_authzen` |
| `/facts/*` | The same functions as for the Permit API, with the option `facts_via_pdp` |

For the Permit API, find the longest route in this table that yours starts with. `{p}` is the
project, and `{e}` the environment.

| Route | 1.0 |
| --- | --- |
| `/v2/api-key/scope` | `permitio:get_scope/1` |
| `/v2/api-key` | `permitio_api_keys` |
| `/v2/auth/elements_login_as` | `permitio_elements` |
| `/v2/projects` | `permitio_projects` |
| `/v2/projects/{p}/envs` | `permitio_environments` |
| `/v2/policy_guards` | `permitio_policy_guards` |
| `/v2/facts/{p}/{e}/users` | `permitio_users` |
| `/v2/facts/{p}/{e}/bulk/users` | `permitio_users` |
| `/v2/facts/{p}/{e}/tenants` | `permitio_tenants` |
| `/v2/facts/{p}/{e}/bulk/tenants` | `permitio_tenants` |
| `/v2/facts/{p}/{e}/role_assignments` | `permitio_role_assignments` |
| `/v2/facts/{p}/{e}/resource_instances` | `permitio_resource_instances` |
| `/v2/facts/{p}/{e}/bulk/resource_instances` | `permitio_resource_instances` |
| `/v2/facts/{p}/{e}/relationship_tuples` | `permitio_relationship_tuples` |
| `/v2/facts/{p}/{e}/set_rules` | `permitio_condition_set_rules` |
| `/v2/facts/{p}/{e}/user_invites` | `permitio_user_invites` |
| `/v2/facts/{p}/{e}/access_requests` | `permitio_access_requests` |
| `/v2/facts/{p}/{e}/proxy_configs` | `permitio_proxy_configs` |
| `/v2/schema/{p}/{e}/resources` | `permitio_resources` |
| `/v2/schema/{p}/{e}/resources/{resource}/actions` | `permitio_resource_actions` |
| `/v2/schema/{p}/{e}/resources/{resource}/action_groups` | `permitio_resource_action_groups` |
| `/v2/schema/{p}/{e}/resources/{resource}/attributes` | `permitio_resource_attributes` |
| `/v2/schema/{p}/{e}/resources/{resource}/relations` | `permitio_resource_relations` |
| `/v2/schema/{p}/{e}/resources/{resource}/roles` | `permitio_resource_roles` |
| `/v2/schema/{p}/{e}/roles` | `permitio_roles` |
| `/v2/schema/{p}/{e}/bulk/roles` | `permitio_roles` |
| `/v2/schema/{p}/{e}/groups` | `permitio_groups` |
| `/v2/schema/{p}/{e}/condition_sets` | `permitio_condition_sets` |
| `/v2/schema/{p}/{e}/users/attributes` | `permitio_user_attributes` |
| `/v2/pdps/{p}/{e}/configs` | `permitio_pdps` |
| `/v2/pdps/{p}/{e}/audit_logs` | `permitio_audit_logs` |
| `/v2/elements/{p}/{e}` | `permitio_elements_configs` |
| `/v2/elements/{p}/{e}/config/{config}/access_requests` | `permitio_elements` |
| `/v2/elements/{p}/{e}/config/{config}/operation_approval` | `permitio_elements` |

In most modules, the HTTP method says which function it is:

| Request | 1.0 |
| --- | --- |
| `GET` of a collection, such as `/users` | `list` for one page, and `all` for all of them |
| `POST` to a collection | `create`, and `assign` for a role assignment |
| `GET` of one object, such as `/users/alice` | `get` |
| `PATCH` of one object | `update` |
| `PUT` of one object | `sync` for a user, and `replace` for a resource |
| `DELETE` of one object | `delete`, and `unassign` for a role assignment |

The names of fields and filters are those of the API, except for these and the fields in
[ERL-1-05](#erl-1-05-the-names-in-a-reply-are-atoms-and-a-field-without-a-value-is-null):

| Before | 1.0 |
| --- | --- |
| `object` of a relationship tuple | `object_key`. As a filter of a list, it is still `object`. |
| `access_request_details` of an access request or an operation approval | `details` |
| `element_config_id` in these details | `elements_config_id` |
| `target_env` of a copy of an environment | `target_environment` |
| `new` in this target | `new_environment` |
| The parameters that start with `attr_` | One option `attributes`, a map of the names and values |
| The parameter `missing_user_policy` | `#{missing_users => Policy}` as the last argument |
| The parameter `detailed` | The functions `list_detailed` and `all_detailed` |
| The parameter `wait`, in seconds | The option `wait`, in milliseconds |

The other functions are in the [API reference][reference].

## Verify the upgrade

Run the tests of the application, and `rebar3 xref`. Test a user who is allowed, a user who is
denied, and a PDP that can't be reached. The last one must not give access. Search the code and the
configuration for `openapi`, `hackney` and `ctx:`.

[docs]: https://docs.permit.io/
[reference]: https://permitio.hexdocs.pm/
[skill]: https://github.com/permitio/permit-erlang/blob/main/.agents/skills/permit-erlang-migrate/SKILL.md
