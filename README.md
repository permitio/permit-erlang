# Permit.io Erlang SDK

Use the Erlang SDK to check whether a user may do an action on a resource. The client asks your
Permit policy decision point (PDP) for each decision. It can also save users, assign roles and
manage the rest of your environment through the Permit API. It works from Elixir too.

[Install](#install) · [First check](#check-your-first-permission) ·
[In your application](#put-the-client-into-your-application) ·
[Permission checks](#permission-checks) · [Failures](#when-a-call-fails) ·
[Users and roles](#users-and-roles) · [Settings](#settings) · [Elixir](#elixir) ·
[Examples](#examples) · [API reference][reference] · [Changelog](CHANGELOG.md) ·
[Migration guide](MIGRATION.md)

## Install

The package and its OTP application are both called `permitio`. It needs Erlang/OTP 27.3.4 or later,
and is tested on OTP 27, 28 and 29. It has no dependencies.

This page describes version 1.0.0. As soon as this version is on [Hex][hex], add it to your
`rebar.config`:

```erlang
{deps, [{permitio, "~> 1.0"}]}.
```

Then name it in the `.app.src` file of your application, so that it starts before yours:

```erlang
{applications, [kernel, stdlib, permitio]}
```

- **With Mix:** see [Elixir](#elixir).
- **From the client that was here before**, the application `openapi`: this is another client, with
  other modules. Follow the [migration guide](MIGRATION.md).
- **Versions of OTP:** a minor release can end the support of a version that OTP itself no longer
  supports.

## Check your first permission

1. **Say who may do what.** In the [Permit dashboard][dashboard], create a resource `document` with
   an action `read`, and a role `viewer` that may do it. Create a user with the key `alice`, and
   give this user the role in the tenant `default`.

2. **Set the API key.** Copy the API key of the environment from the dashboard. It is a secret, so
   keep it on your server and out of your code:

   ```sh
   export PERMIT_API_KEY='<the API key>'
   ```

3. **Start a PDP.** It runs next to your application, and holds a copy of your policy and data:

   ```sh
   docker run --detach --publish 127.0.0.1:7766:7000 \
     --env PDP_API_KEY="$PERMIT_API_KEY" permitio/pdp-v2:latest
   ```

   It needs some seconds to load them, and a check before that fails. To try the SDK without Docker,
   run `export PERMIT_PDP_URL=https://cloudpdp.api.permit.io` instead. This PDP
   [does less](#choose-a-pdp).

4. **Start a shell with the package.** Use your own project, or make one with
   `rebar3 new app my_app`. Put the package into `deps` of its `rebar.config`, as in
   [Install](#install), and run this in its folder:

   ```sh
   rebar3 shell
   ```

5. **Ask for a decision:**

   ```erlang
   {ok, _} = application:ensure_all_started(permitio).
   {ok, Permit} = permitio:start_link(#{}).
   permitio:check(Permit, ~"alice", ~"read", ~"document").
   ```

   The last line answers `{ok,true}`. Take the role from the user, and it answers `{ok,false}` as
   soon as the PDP has the change. If it answers `{error, ...}`, the `message` in it says what to
   look at.

`start_link/1` reads the API key from `PERMIT_API_KEY`, and looks for the PDP at
`http://localhost:7766` if `PERMIT_PDP_URL` is not set. You can also pass both, as in
`#{api_key => Key, pdp_url => Url}`. [Settings](#settings) has the others.

The client is linked to the process that starts it. In a shell, a mistake in a later line ends that
process, and the client with it. Then run `f(Permit).`, so that the shell forgets the old client, and
start it again.

Texts are binaries. `~"alice"` is the short form of `<<"alice"/utf8>>`. A string such as `"alice"`
is refused, and so is an atom.

These words are in all of the SDK:

| Word | Meaning | In the examples |
| --- | --- | --- |
| User | Somebody or something that acts, with a key that your application chooses | `alice` |
| Action | What a user can do | `read` |
| Resource | What the user does it to: a type, or one object of the type | `document`, `document:report-7` |
| Tenant | A customer or a team of your application, whose data is separate from that of others. A new environment has one with the key `default`. | `acme` |
| Role | A set of permissions. A user has it in a tenant or on one object. | `viewer` |
| Environment | A policy and data of its own, such as one for tests and one for production | `staging` |
| PDP | The policy decision point, which answers the checks for one environment | |

## Put the client into your application

Start one client under a supervisor of your application, and give it a name:

```erlang
-module(my_app_sup).
-behaviour(supervisor).

-export([start_link/0, init/1]).

start_link() ->
    supervisor:start_link(?MODULE, []).

init([]) ->
    {ok, {#{strategy => one_for_one}, [permitio:child_spec(#{name => my_permit})]}}.
```

Then every process of your application can use the name:

```erlang
{ok, IsAllowed} = permitio:check(my_permit, UserId, ~"read", ~"document").
```

- **One client is enough.** Each call runs in the process that makes it, and has a connection of its
  own while it runs. The client process only hands out the connections, so it is no bottleneck.
- **The API key** can also come from a function. The client calls it when it starts, so a restart
  reads a new key: `#{api_key => fun() -> my_secrets:read(permit) end}`.
- **A wrong option** stops the start of the supervisor. The error names the option, and never shows
  its value.
- **Without a supervisor**, such as in a script, end the client with `permitio:stop/1`.

Take the key of the user from the session that you authenticated, and not from the request.

## Permission checks

`check` answers with `{ok, true}` or `{ok, false}`. A user is a key, or a map with a key and
attributes. A resource is a text or a map:

```erlang
Alice = #{key => ~"alice", attributes => #{department => ~"finance"}},
Report = #{type => ~"document", key => ~"report-7", tenant => ~"acme"},
{ok, IsAllowed} = permitio:check(my_permit, Alice, ~"read", Report, #{context => #{ip => Ip}}).
```

**Always look at the answer.** `{ok, _} = permitio:check(...)` also goes on if the PDP denies the
action. Match `{ok, true}`, or use the value as above.

| Resource | What the check is about |
| --- | --- |
| `~"document"` | The resource type, in the default tenant |
| `~"document:report-7"` | One object, in the default tenant |
| `#{type => ~"document", tenant => ~"acme"}` | The resource type, in the tenant `acme` |
| `#{type => ~"document", key => ~"report-7", tenant => ~"acme"}` | One object, in the tenant `acme` |

- **Tenant.** A resource that names no tenant is in the default tenant of the client. That is
  `default`, unless you set another one. If your application has several tenants, start the client
  with `default_tenant => none`. A check without a tenant is then an error, so you notice one that
  you forgot. The PDP counts the roles that the user has in the tenant that you name, and does not
  check that the object is in it. Take the tenant from your own data, and not from the request.
- **Attributes** of the user and the resource count for this check only, and don't change what
  Permit has stored. Take them from data that you trust. The rules for the values are in
  [Attributes](#attributes).
- **Context** is what your policy can read about the request, such as an IP address. The option
  `context` of the client adds the same values to every check.
- **Names in a map** are atoms. A name that the SDK does not know is an error, so a misspelled
  `tenant` never becomes a check in the default tenant.

### Many objects

`filter_objects` takes a list, and returns the entries that the user may act on. It sends one
request. The function in `resource` says which resource each entry is:

```erlang
Reports = [#{id => ~"report-7", title => ~"Budget"}, #{id => ~"report-8", title => ~"Salaries"}],
ResourceOf = fun(#{id := Id}) -> #{type => ~"document", key => Id, tenant => ~"acme"} end,
{ok, Readable} =
    permitio:filter_objects(my_permit, UserId, ~"read", Reports, #{resource => ResourceOf}),
Titles = [Title || #{title := Title} <- Readable].
```

`bulk_check` makes different checks with one request. The answers are in the order of the checks:

```erlang
{ok, [MayRead, MayDelete]} = permitio:bulk_check(my_permit, [
    #{user => UserId, action => ~"read", resource => ~"document:report-7"},
    #{user => UserId, action => ~"delete", resource => ~"document:report-7"}
]).
```

If one answer can't be read, the whole call is an error. The PDP limits the size of a request, so
split a list with many thousands of entries.

### Other questions

What a user may do, and where:

```erlang
%% All tenants and objects, or only some of them.
{ok, Found} = permitio:get_user_permissions(my_permit, UserId, #{tenants => [~"acme"]}),
[
    %% __tenant:acme: [<<"document:read">>]
    io:format("~ts: ~tp~n", [Object, Permissions])
 || Object := #{permissions := Permissions} <- Found
],

%% The tenants in which the user has a role.
{ok, Tenants} = permitio:get_user_tenants(my_permit, UserId),
Keys = [Key || #{key := Key} <- Tenants],

%% The tenants in which the user may read documents. Only the PDP container answers this.
{ok, Readable} = permitio:check_in_all_tenants(my_permit, UserId, ~"read", ~"document").
```

Who may do something:

```erlang
Report = #{type => ~"document", key => ~"report-7", tenant => ~"acme"},
{ok, #{users := Users}} = permitio:get_authorized_users(my_permit, ~"read", Report),
Keys = maps:keys(Users).
```

Whether a user may send an HTTP request. The URL mapping rules of your environment say which action
and resource it is, and the PDP denies a URL without a rule. Only the PDP container answers this:

```erlang
Request = #{method => ~"GET", url => ~"https://app.example.com/documents/report-7"},
{ok, IsAllowed} = permitio:check_url(my_permit, UserId, Request, ~"acme").
```

`get_local_role_assignments` and `get_all_local_role_assignments` read the role assignments that the
PDP container holds. They are data and not a decision, so use `check` to allow something.

[Decisions](docs/decisions.md) says how the client reads each reply of the PDP, and what the PDP
leaves out.

### AuthZEN

`permitio_authzen` asks the same kinds of questions in the terms of the AuthZEN standard:

```erlang
{ok, #{decision := IsAllowed}} = permitio_authzen:evaluation(my_permit, #{
    subject => #{type => ~"user", id => UserId},
    action => ~"read",
    resource => #{type => ~"document", id => ~"report-7", tenant => ~"acme"}
}).
```

These calls never use the default tenant of the client. Name the tenant of each resource.

## When a call fails

No function raises an exception for a failed call. It returns `{error, Error}`, and a check that
failed is never `{ok, false}`: that always means that the PDP denied the action. Keep the data
protected when there is no decision. It is good to have one module that does this for your
application:

```erlang
-module(report_access).
-include_lib("kernel/include/logger.hrl").

-export([may_read/2]).

may_read(UserId, ReportId) ->
    Report = #{type => ~"document", key => ReportId, tenant => ~"acme"},
    case permitio:check(my_permit, UserId, ~"read", Report) of
        {ok, true} ->
            true;
        {ok, false} ->
            false;
        {error, #{message := Message}} ->
            ?LOG_ERROR(~"No access, because the check failed: ~ts", [Message]),
            false
    end.
```

An error is a map. `kind` is for a `case`, and `message` is a line for your log. It starts with the
name of the operation, and never has the API key in it. It quotes the text of the server, which can
repeat a value that you sent, such as an email:

| Kind | Meaning |
| --- | --- |
| `unauthorized`, `forbidden`, `not_found`, `conflict` | An error reply with status 401, 403, 404 or 409 |
| `validation` | Status 422. `fields` names what was not accepted. |
| `rate_limited` | Status 429. `retry_after` has the milliseconds to wait, if the server says so. |
| `server` | A status from 500 |
| `api` | Any other error status |
| `connection` | No connection, or no complete reply. The server can still have carried out the request. |
| `timeout` | The call reached its time limit. The same is true here. |
| `unexpected_response` | A reply that the client can't use, such as a redirect or a decision that is missing |
| `invalid_argument` | A mistake in the call, such as a blank key or filter, or an unknown name in a map. Nothing was sent. |
| `invalid_config` | A wrong option of `start_link/1` |
| `closed` | The client is not running, or was stopped during the call |

An error reply also has `status`, and `code`, `detail`, `request_id` and `additional_info` if the
server sent them. If the API refuses to approve an invite with status 400, `detail`, `fields` and
`additional_info` are [hidden values](#hidden-values), because they can have personal data.

A later version can add a kind, so end each `case` with a clause for the others:

```erlang
case permitio_users:update(my_permit, UserId, #{first_name => ~"Ann"}) of
    {ok, _User} ->
        ok;
    {error, #{kind := not_found}} ->
        no_such_user;
    {error, #{kind := validation, fields := Fields}} ->
        {not_accepted, [Location || #{location := Location} <- Fields]};
    {error, #{message := Message}} ->
        {error, Message}
end.
```

### Time limits and repeats

A call takes at most 30 seconds, with all of its attempts and waits. All times in the SDK are in
milliseconds. Set a shorter limit for the PDP where a user waits for the check:

```erlang
{ok, Permit} = permitio:start_link(#{timeout => 10_000, pdp_timeout => 2_000, max_retries => 2}),

%% The same connections, with another limit for this call.
Quick = permitio:with_timeout(Permit, 500),
{ok, IsAllowed} = permitio:check(Quick, UserId, ~"read", ~"document").
```

Before it returns an error, the client sends a request again up to 3 times if that is safe. A check,
a read, a delete, assigning a role and creating a relationship tuple are safe to repeat, also after
a server error or a lost reply. Any other `create`, and an `update`, are repeated only after status
429, when the server refused them. `max_retries => 0` turns the repeats off. The
[complete rules](docs/http-client.md#sending-a-request-again) are in the page about the HTTP client.

If a request to delete one object fails without a clear answer, and the next attempt finds no such
object, the delete succeeds. The client can't tell then whether the first attempt worked, or the key
or the environment was wrong. Other removals, such as `permitio_users:unassign_role`, return an
error of the kind `not_found` in this case, although the first attempt may have worked. So does a
delete that your application itself repeats, for example after a `timeout`.

## Users and roles

Save a user when they log in, and give them a role in a tenant:

```erlang
%% Once for each customer. The kind of the error is conflict if there is already a tenant acme.
{ok, _} = permitio_tenants:create(my_permit, #{key => ~"acme", name => ~"Acme Inc."}),

%% At each login.
{ok, #{created := IsNew}} = permitio_users:sync(my_permit, #{
    key => ~"alice", email => ~"alice@example.com", first_name => ~"Alice"
}),
Viewer = #{role => ~"viewer", tenant => ~"acme"},
{ok, _} = permitio_users:assign_role(my_permit, ~"alice", Viewer),

{ok, Assignments} = permitio_pages:to_list(permitio_users:get_assigned_roles(my_permit, ~"alice")),
[io:format("~ts in ~ts~n", [Role, Tenant]) || #{role := Role, tenant := Tenant} <- Assignments],

%% When alice leaves the team.
ok = permitio_users:unassign_role(my_permit, ~"alice", Viewer).
```

`sync` creates the user, or updates the one with the same key. A field that you leave out stays as
it is, and `sync` never removes a role.

A misspelled field is an error with its name, before anything is sent. A reply is a map with atoms
as names, and has all fields of its type: one without a value is `null`. The type
`t:permitio_models:user_read/0` lists those of a user. Only two types that are also a part of
requests leave out a field without a value: `t:permitio_models:mapping_rule/0` and
`t:permitio_models:jwks_config/0`.

A time is a text such as `~"2026-01-02T03:04:05Z"`, and the module `calendar` reads it:

```erlang
{ok, #{created_at := Time}} = permitio_users:get(my_permit, UserId),
Milliseconds = calendar:rfc3339_to_system_time(binary_to_list(Time), [{unit, millisecond}]).
```

### Resources and roles in code

You can set up the resources and roles in the dashboard, as for the first check, or in code:

```erlang
{ok, _} = permitio_resources:create(my_permit, #{
    key => ~"invoice", name => ~"Invoice", actions => #{read => #{}, pay => #{}}
}),
{ok, _} = permitio_roles:create(my_permit, #{
    key => ~"accountant", name => ~"Accountant", permissions => [~"invoice:read"]
}),
{ok, _} = permitio_roles:assign_permissions(my_permit, ~"accountant", [~"invoice:pay"]).
```

A permission is a resource and one of its actions. `assign_permissions` and `remove_permissions`
change some permissions of a role, and an `update` with `permissions` replaces all of them.
[Examples](#examples) has the other parts of a policy, such as roles on single objects and rules on
attributes.

### Lists

`list` reads one page. `all` returns an iterator over all pages, which sends nothing until you read
it with `permitio_pages`:

```erlang
Options = #{role => ~"viewer", page => 1, per_page => 50},
{ok, #{items := Users, total_count := Total}} = permitio_users:list(my_permit, Options),

Iterator = permitio_users:all(my_permit, #{role => ~"viewer"}),
{ok, Count} = permitio_pages:fold(fun(_User, Sum) -> Sum + 1 end, 0, Iterator),
{ok, Everyone} = permitio_pages:to_list(Iterator).
```

A page has 30 items if you don't say `per_page`. `total_count` and `page_count` are `null` for a
list whose reply has no counts.

Each page is a call that can fail. `fold/3` and `to_list/1` then return only the error. To keep what
you have, or to stop early, read one page at a time:

```erlang
each_page(Iterator) ->
    case permitio_pages:next(Iterator) of
        {ok, Users, Rest} ->
            store(Users),
            each_page(Rest);
        done ->
            ok;
        {error, Error} ->
            %% The same iterator asks for this page again.
            {stopped_at, Iterator, Error}
    end.
```

### null and not set

In an update, a field that you leave out stays as it is, and `null` clears it:

```erlang
%% The first name changes, the last name is cleared, and the email stays as it is.
{ok, _} = permitio_users:update(my_permit, UserId, #{first_name => ~"Ann", last_name => null}).
```

What `null` does depends on where it is, and the type of each request says where it can be:

| `null` in | Does |
| --- | --- |
| A field of an update that can be cleared | It clears the stored value. |
| `email`, `first_name` and `last_name` of the user of a check | It counts as not set. |
| Any other field, and the key or tenant of a resource in a check | It is an error, and nothing is sent. |
| A filter of a list. An empty list `[]` and a blank text count the same. | It is an error, and nothing is sent. |

The last row protects you from a lookup that found nothing: without it, `#{role => null}` would list
every user. Only the filter `role` of users can be empty: `#{role => ~""}` lists the users who have
no role. `undefined` is an error everywhere. If a value may be missing, leave out its name:

```erlang
IsSet = fun(_Name, Value) -> Value =/= undefined end,
User = maps:filter(IsSet, #{key => UserId, email => Email}),
{ok, _} = permitio_users:sync(my_permit, User).
```

### Hidden values

Personal data and secrets in a reply are functions, so that no print, log or crash report shows them
by accident. Call the function to read the value, or open a whole reply with `permitio:reveal/1`:

```erlang
{ok, #{email := Hidden} = User} = permitio_users:get(my_permit, UserId),
Address =
    case Hidden of
        null -> ~"no email";
        _ -> Hidden()
    end,
#{attributes := Attributes} = permitio:reveal(User),
Level = maps:get(~"level", Attributes, 0).
```

| In | Hidden fields |
| --- | --- |
| Users, also as a part of other replies | `email`, `first_name`, `last_name`, `attributes` |
| Tenants, roles, objects and other things with attributes | `attributes` |
| Access requests and operation approvals | `requesting_user_email`, `requesting_user_first_name`, `requesting_user_last_name` |
| Audit logs | `user_email`, `user_name`, `context`, `input`, `result`, `raw_data`, `organization_object`, `project_object`, `environment_object`, `pdp_config_object` |
| Projects, environments and configs of Permit Elements | `settings` |
| Webhooks | `url` |
| Mapping rules of proxy configs | `headers` |
| The `error` of a task that copies an environment or changes a policy guard | `additional_info` |
| Credentials: API keys, proxy configs and the login to Permit Elements | `secret`, `token`, `elements_token`, `redirect_url` |

- Keys are not hidden, so use keys that say nothing about a person.
- A hidden value can go into a request as it is, also as the user of a check:
  `permitio:check(my_permit, Email, ~"read", ~"document")`. No error of the check shows it.
- Don't store a hidden value, and don't send it to another node. Store what `permitio:reveal/1`
  returns.
- The attributes of tenants and objects in the replies of the PDP are hidden too, as are `context`
  and `properties` of `permitio_authzen`.

### Attributes

Attributes are a map. A value can be a binary, a number, `true`, `false`, `null`, a list or another
map:

```erlang
{ok, _} = permitio_users:sync(my_permit, #{
    key => UserId,
    attributes => #{level => 3, teams => [~"finance", ~"audit"], address => #{country => ~"NL"}}
}).
```

- The names can be atoms or binaries. In a reply they are always binaries, so `level` comes back as
  `~"level"`.
- New attributes in a `sync` or an `update` replace all old ones, so send every one that has to
  stay.
- **A string is a list of numbers** in Erlang, so `"NL"` is sent as `[78,76]`. Write `~"NL"`.
- Any other value, such as an atom or a tuple, is an error.
- A number that Permit stores has to fit into 64 bits. Send a longer one as a text.

### See a change in the next check

A PDP gets each change from Permit a moment after the API call returns. A check right after a write
can still use the old data. If your application needs the change at once, send facts through the PDP
container and let it wait:

```erlang
{ok, Permit} = permitio:start_link(#{facts_via_pdp => true, wait_for_sync => {5_000, fail}}),
Viewer = #{role => ~"viewer", tenant => ~"default"},
{ok, _} = permitio_users:assign_role(Permit, ~"alice", Viewer),
%% The PDP knows the role now.
{ok, IsAllowed} = permitio:check(Permit, ~"alice", ~"read", ~"document").
```

- **What goes through the PDP:** calls for users, tenants, role assignments, resource instances and
  relationship tuples, except `permitio_users:get_assigned_roles`. The container sends each one on
  to the API. All other calls go to the API directly.
- **What waits:** creating, updating or syncing a user, assigning or unassigning a role, creating a
  tenant, creating or updating a resource instance, and creating a relationship tuple. No other call
  waits. For a user with role assignments, the wait is for the user, and a role can come later. To
  wait for a role, assign it by itself.
- **How long:** these calls have the time limit `api_timeout`, not `pdp_timeout`, and the wait is
  added to it. For another wait in one place, use the view that
  `permitio:wait_for_sync(Permit, 10_000)` returns. It refuses a call that goes through the PDP and
  cannot wait. A call that goes to the API directly, such as one for a group or a user invite, works
  on the view and does not wait. Without `wait_for_sync`, the container waits up to 10 seconds by
  default, and the time limit stays the same. Keep the wait well below 60 seconds: after that time,
  the container by default ends the call with status 502, even if Permit made the change.
- **If the change takes longer:** with `fail` the call returns an error with status 424, although
  Permit has made the change. With `ignore` it returns as usual. With a number alone, the settings
  of the container decide. By default that is `ignore`. A view with a number alone keeps the `fail`
  or `ignore` of the client.
- **Other PDPs:** the writes above reach the container, and others with the same PDP configuration.
  Except for the removal of a role, Permit does not send them to PDPs of the environment with
  another configuration, which can use the old data until they read all their data again. If you
  have such PDPs, leave `facts_via_pdp` off.
- **Which environment:** always that of the API key that the container has. The scope of the client
  does not apply.
- **Which keys:** these calls refuse a key with a backslash, `?`, `#` or an escape such as `%20`, or
  with a semicolon at its end.
- **Which PDP:** only the container. The cloud PDP does not serve these calls. A container before
  version 0.9.17 uses only the last value of a filter with several values, such as the option `user`
  of `permitio_role_assignments:list/2`, and gives no error. With such a container, make one call
  for each value.

### Another project or environment

The client acts on the project and environment of its API key. If the key can reach others,
`with_scope` returns a view for one of them, on the same connections:

```erlang
Staging = permitio:with_scope(my_permit, ~"my-project", ~"staging"),
{ok, #{key := Key}} = permitio_users:get(Staging, UserId).
```

A view is a value and not a process. Every function takes one in place of the client, and you need
not stop it.

**The scope is only for calls to the Permit API.** It does not change decisions:
`permitio:check(Staging, ...)` asks the same PDP, which decides with the data of its own
environment. To check permissions in another environment, start a second client with the URL of a PDP
for it.

With `facts_via_pdp`, the calls for facts with a view of `with_scope` are an error, because the PDP
would act on the wrong environment. Use a client without `facts_via_pdp` for them.

## Settings

These are the options of `permitio:start_link/1` and `permitio:child_spec/1`. An option wins over
the environment variable, and an empty variable counts as not set. The client checks all options
when it starts, and sends nothing then.

| Option | Environment variable | Default |
| --- | --- | --- |
| `api_key` | `PERMIT_API_KEY` | None, required |
| `pdp_url` | `PERMIT_PDP_URL` | `http://localhost:7766` |
| `api_url` | `PERMIT_API_URL` | `https://api.permit.io` |
| `name` | | None. Use the process that `start_link/1` returns. |
| `timeout`, or `api_timeout` and `pdp_timeout` | | 30000 milliseconds for a whole call |
| `max_retries` | | 3 further attempts |
| `max_backoff` | | At most 5000 milliseconds between two attempts |
| `scope` | | The project and environment of the API key. Another one is `#{project => ~"my-project", environment => ~"staging"}`. |
| `default_tenant` | | `default`. With `none`, a check without a tenant is an error. |
| `context` | | None. Every decision sends it to the policy. |
| `facts_via_pdp`, `wait_for_sync` | | Off. See [See a change in the next check](#see-a-change-in-the-next-check). |
| `ca_file` | | The certificates of the system. See [TLS](docs/http-client.md#tls). |
| `api_proxy`, `pdp_proxy` | | None. See [Proxies](docs/http-client.md#proxies). |
| `logger` | | None |

- **A key from a file** often ends with a line break, which is refused. Cut it with `string:trim/1`.
- **The first call that needs the project and environment** asks the API which ones the key has.
  That is one more request for each client. With `scope`, the client does not have to ask. Checks
  never need them. `permitio:get_scope/1` asks for them too, so it is a way to test an API key.
- **A client can't change.** `with_timeout` and `with_scope` return a view of it. For a new API key,
  restart it.
- **A release upgrade** that replaces the SDK while a client runs is not supported. Restart the
  client then.

[The HTTP client](docs/http-client.md) describes connections, proxies, certificates and limits.

### Log

The client logs nothing by default. The option `logger` takes a function of a level and a report,
and `fun logger:log/2` is one:

```erlang
{ok, Permit} = permitio:start_link(#{logger => fun logger:log/2}).
```

Each request gives one report with the level `debug`, such as:

```erlang
#{
    method => ~"GET",
    route => ~"/v2/facts/{proj_id}/{env_id}/users/{user_id}",
    status => 200,
    duration_ms => 12,
    attempt => 1
}
```

No report has a key, a header or a body. Without a reply, `status` is `connection`, `timeout` or
`unexpected_response`. Options that do not go together well give one report with the level `warning`
when the client starts. An error in your function does not change the call.

Erlang does not show the level `debug` by default. To see these reports without those of all other
applications, choose the level yourself: `fun(_Level, Report) -> logger:notice(Report) end`.

## Elixir

Add the package to `mix.exs`, as soon as version 1.0.0 is on [Hex][hex]:

```elixir
defp deps do
  [{:permitio, "~> 1.0"}]
end
```

Start the client in the supervision tree of your application:

```elixir
children = [{:permitio, %{name: :my_permit}}]
Supervisor.start_link(children, strategy: :one_for_one)
```

The functions are the same as in Erlang, and the strings of Elixir are right for all texts:

```elixir
require Logger

def may_read?(user_id, report_id) do
  report = %{type: "document", key: report_id, tenant: "acme"}

  case :permitio.check(:my_permit, user_id, "read", report) do
    {:ok, decision} ->
      decision

    {:error, %{message: message}} ->
      Logger.error("No access, because the check failed: #{message}")
      false
  end
end
```

- **Never write `if :permitio.check(...)`.** The answer is a tuple, which always counts as true.
  Match `{:ok, true}`.
- **Maps need atoms as names**, as in `%{type: "document"}`. A map such as `%{"type" => "document"}`
  is refused, but attributes and contexts can have both.
- **A field without a value is `:null`**, which also counts as true in an `if`, so match on it.
  `nil` is an error in a request.
- **Read a hidden value** with a dot: `user.email.()`. `:permitio.reveal(user)` opens all of them. A
  request takes it as it is: `:permitio.check(:my_permit, user.email, "read", "document")`.

## Tests of your application

Keep the calls to the SDK in one module of your application, such as `report_access` above. The
tests of the rest can then replace that module. To test the module itself, start a client with a
made-up `api_key`, and set `pdp_url` to a local HTTP server that answers `{"allow": true}`,
`{"allow": false}` or an error.

## Examples

Each part of the API has a module, and each module has a short program to start from. The tests of
this repository run these programs against a local server that stands in for Permit.

| | Modules, each with its example |
| --- | --- |
| Checks | [`permitio`](https://github.com/permitio/permit-erlang/blob/main/examples/check_example.erl), [`permitio_authzen`](https://github.com/permitio/permit-erlang/blob/main/examples/authzen_example.erl) |
| People | [`permitio_users`](https://github.com/permitio/permit-erlang/blob/main/examples/users_example.erl), [`permitio_tenants`](https://github.com/permitio/permit-erlang/blob/main/examples/tenants_example.erl), [`permitio_role_assignments`](https://github.com/permitio/permit-erlang/blob/main/examples/role_assignments_example.erl), [`permitio_groups`](https://github.com/permitio/permit-erlang/blob/main/examples/groups_example.erl), [`permitio_user_invites`](https://github.com/permitio/permit-erlang/blob/main/examples/user_invites_example.erl), [`permitio_user_attributes`](https://github.com/permitio/permit-erlang/blob/main/examples/user_attributes_example.erl) |
| Objects | [`permitio_resource_instances`](https://github.com/permitio/permit-erlang/blob/main/examples/resource_instances_example.erl), [`permitio_relationship_tuples`](https://github.com/permitio/permit-erlang/blob/main/examples/relationship_tuples_example.erl) |
| Policy | [`permitio_resources`](https://github.com/permitio/permit-erlang/blob/main/examples/resources_example.erl), [`permitio_resource_actions`](https://github.com/permitio/permit-erlang/blob/main/examples/resource_actions_example.erl), [`permitio_resource_action_groups`](https://github.com/permitio/permit-erlang/blob/main/examples/resource_action_groups_example.erl), [`permitio_resource_attributes`](https://github.com/permitio/permit-erlang/blob/main/examples/resource_attributes_example.erl), [`permitio_resource_relations`](https://github.com/permitio/permit-erlang/blob/main/examples/resource_relations_example.erl), [`permitio_roles`](https://github.com/permitio/permit-erlang/blob/main/examples/roles_example.erl), [`permitio_resource_roles`](https://github.com/permitio/permit-erlang/blob/main/examples/resource_roles_example.erl), [`permitio_condition_sets`](https://github.com/permitio/permit-erlang/blob/main/examples/condition_sets_example.erl), [`permitio_condition_set_rules`](https://github.com/permitio/permit-erlang/blob/main/examples/condition_set_rules_example.erl), [`permitio_policy_guards`](https://github.com/permitio/permit-erlang/blob/main/examples/policy_guards_example.erl) |
| Account | [`permitio_projects`](https://github.com/permitio/permit-erlang/blob/main/examples/projects_example.erl), [`permitio_environments`](https://github.com/permitio/permit-erlang/blob/main/examples/environments_example.erl), [`permitio_api_keys`](https://github.com/permitio/permit-erlang/blob/main/examples/api_keys_example.erl) |
| PDPs | [`permitio_audit_logs`](https://github.com/permitio/permit-erlang/blob/main/examples/audit_logs_example.erl), [`permitio_pdps`](https://github.com/permitio/permit-erlang/blob/main/examples/pdps_example.erl), [`permitio_proxy_configs`](https://github.com/permitio/permit-erlang/blob/main/examples/proxy_configs_example.erl) |
| Permit Elements | [`permitio_elements`](https://github.com/permitio/permit-erlang/blob/main/examples/elements_example.erl), [`permitio_elements_configs`](https://github.com/permitio/permit-erlang/blob/main/examples/elements_configs_example.erl), [`permitio_access_requests`](https://github.com/permitio/permit-erlang/blob/main/examples/access_requests_example.erl) |

Some parts are early access: the API may change, and this client with it, also in a minor release.
These are `permitio_policy_guards`, `permitio_access_requests`, `permitio_elements_configs`,
`permitio_elements` apart from `login_as`, and the functions of `permitio_groups` that list the
users, roles, children or parents of a group.

## Choose a PDP

The PDP container runs next to your application. The cloud PDP, `https://cloudpdp.api.permit.io`,
needs no setup and does less:

| | Container | Cloud PDP |
| --- | --- | --- |
| `check`, `bulk_check`, `filter_objects`, `get_user_permissions`, `get_user_tenants`, `get_authorized_users`, `permitio_authzen` | Yes | Yes |
| `check_in_all_tenants`, `check_url`, `get_local_role_assignments` | Yes | No. The error says that only the container serves the call. |
| Attribute-based rules (ABAC) | Yes | **No, and the reply does not say so.** A check then ignores these rules. |
| `facts_via_pdp` and `wait_for_sync` | Yes | No. The client gives the `logger` a warning when it starts. |

The container needs the API key of the same environment as your client. Use `https:` for a PDP on
another machine, because each request holds the API key. The [PDP guide][pdp] shows how to run it in
production.

## Help

- The [API reference][reference] describes every module and function. The docs of the newest release
  are on [GitHub Pages][pages] too.
- Read the [Permit documentation][docs], or [report a bug][issues]. Report a security issue
  [privately](https://github.com/permitio/permit-erlang/blob/main/SECURITY.md).
- To change the SDK, see
  [Contributing](https://github.com/permitio/permit-erlang/blob/main/CONTRIBUTING.md).

Licensed under [Apache 2.0](https://github.com/permitio/permit-erlang/blob/main/LICENSE).

[dashboard]: https://app.permit.io/
[docs]: https://docs.permit.io/
[hex]: https://hex.pm/packages/permitio
[issues]: https://github.com/permitio/permit-erlang/issues
[pages]: https://permitio.github.io/permit-erlang/
[pdp]: https://docs.permit.io/how-to/deploy/deploy-to-production/
[reference]: https://permitio.hexdocs.pm/
