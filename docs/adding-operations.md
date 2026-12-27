# Add an API operation

Each entry of `operations` in [`api-specs/ir.json`](../api-specs/README.md) has one public function
that sends it. This page shows how to write one. `src/permitio_users.erl` and its test are the model
to follow, so read them first. `permitio_examples_tests` compiles and runs the code of this page.

## The service

The entry gives the names: `service` is the module, `method` is the function, both in snake case.
`resourceRoles.assignPermissions` is `permitio_resource_roles:assign_permissions`.

```erlang
-module(permitio_users).
-moduledoc "The users of an environment.".

-export([list/1, list/2, all/1, all/2, get/2, update/3, delete/2]).
-export_type([list_options/0]).

-doc """
The options of `list/2` and `all/2`. All can be left out.

- `search`: only users whose key, email, first name or last name has this text, in upper or lower
  case.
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
    role => binary(),
    include_resource_instance_roles => boolean(),
    page => pos_integer(),
    per_page => pos_integer()
}.

-define(FILTERS, [
    {search, text},
    {role, any_text},
    {include_resource_instance_roles, flag}
]).

-doc "Returns the first page of the users, as `list/2` does.".
-spec list(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:user_read())} | {error, permitio:error()}.
list(Client) ->
    list(Client, #{}).

-doc "Returns one page of the users that the options select.".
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
```

A public function only describes the request. `permitio_call` sends it, and turns every failure into
an error map. The type `request()` in `src/permitio_call.erl` lists all that a description can have.

## Rules

- **Parameters.** The client, then the `arguments` with `required` in their order, then a map of
  options if there is a filter, a page or an optional argument. Offer the function without the
  options too. No function has more than 5 parameters. A function of access requests takes the
  config, the user and the tenant as one map.
- **Request.** Copy `name` as `operation`, `http_method` and `path`. Errors and the logger show the
  name. Write the path whole, so that a search for a route finds it, and never put a key into it
  yourself. `args` has a value for each name in the path. `{proj_id}` and `{env_id}` are filled in
  from the scope of the client, unless `source` in `path_parameters` is `argument`.
- **Body.** `{Type, Name, Value}`. `Type` is a type of `permitio_model_specs`, such as
  `{model, user_create}`, and `Name` the name of the argument, for messages such as
  `user.email is not valid UTF-8`. For the form `wrapped_list`, take the list, and give the name of
  the field as `field`. `check` is a function that gets the JSON of the body and refuses with
  `permitio_codec:refuse/2` what `refuses` of the entry lists.
- **Reply.** The type of the value, or a function that makes it from the JSON, and from the status
  if it takes two arguments. Without `reply` the function returns `ok`.
- **Options.** One table with a line for each row of `query` whose `source` is `filter`. The kind of
  a text is `text`, or `texts` for several values. An option that is not in the table is refused,
  and so are `null`, a blank text and an empty list: a filter that is empty by accident would return
  everything. Only the `role` of users has the kind `any_text`, because an empty text finds those
  without a role. A type such as `list_options()` describes the map.
- **Lists.** Offer `list` with `permitio_call:page/2`, which returns one page, and `all` with
  `permitio_call:all/2`, which returns an iterator. Both add `page` and `per_page` to the table. If
  the largest page is not 100, give it as `max_per_page`. An iterator ends at the first empty page,
  so `elements.listOperationApprovals`, which can give an empty page before the end, has none.
- **Server.** `server => pdp` sends to the PDP, where the scope does not apply. Add
  `container_only => true` to a route that the cloud PDP does not serve, so that its error says so.
- **Errors.** No `try`, no `throw` and no guard on a public function. A guard that fails would raise
  an error whose stack trace holds the arguments.
- **Credentials.** No error, print, trace or crash report may show one, also if the server sends it
  back. A field that is `secret` in `ir.json` is known already. Use `token` for a credential that
  replaces the API key, and the function `secrets` for others in the body. Test it with an error
  reply that repeats the credential.
- **Docs.** `-doc` of a function says what it does and returns, whether it can wait for the PDP, and
  the kinds of errors that a caller can act on. `-doc` of `list_options()` says what each option
  means, once for `list` and `all`. The fields of a model have their docs in `permitio_models`. For
  the `stage` `early-access` it says that the API can change, and the function with it, also in a
  minor release. `permitio_docs_tests` runs the code in a `-doc` against a local server.

A service uses `permitio_call` and `permitio_codec`, and no other internal module. A public type or
specification names no type of an internal module: `tools/api_snapshot.escript` checks this.

## Models

`src/generated` is written from `ir.json`. Do not edit it.

```sh
python3 api-specs/kit.py models
```

Two changes of `ir.json` break the code of users, so they wait for the next major version, with an
entry in `MIGRATION.md`: a field of a reply that becomes `secret` or `redacted`, because it is then
a function, and a field that gets or loses `clears`, because `null` then does something else.

If `refuses` of a field has `blank`, the codec refuses a blank text and names the field. The emitter
stops at any other rule that it does not know. `_NULL_IF_LEFT_OUT` in `api-specs/emitter.py` names
the fields that the API requires but that cannot be `null` in a map: the SDK sends `null` only if
the caller leaves the field out, because a `null` by accident would make a role wider.

## Facts

The services for users, tenants, role assignments, resource instances and relationship tuples have
`server => facts`. With the option `facts_via_pdp` of the client, these calls go to the PDP
container, where the scope does not apply. Write the route of the API in both cases. An operation
has a `container_path` in `ir.json` if the container serves it.

If `waits_for_sync` is true, add `waits => true`, and say in the docs that the call can wait. A view
of `permitio:wait_for_sync/2` refuses every other call with `server => facts`, and all of them if
the client is without `facts_via_pdp`. It changes nothing for a call without `server => facts`,
which does not wait. The wait is added to the time limit of the call. Do not add it yourself.

## When to send again

`rule` in `resend` of the entry says it. Name it as `resend` only if it is not the default:

| Rule | Sent again after | Default for |
| --- | --- | --- |
| `if_failed` | 429, 500, 502, 503, 504, a lost connection | `get`, `put`, `delete` |
| `if_refused` | 429 | `post`, `patch` |
| `if_failed_or_conflict` | The same as `if_failed`, and 409 | |
| `never` | | |

After a failure other than 429, `if_failed` also repeats a 409, because the server can still be at
work on the first request. A call that ran out of time is never sent again.

An entry can also have `exceptions`, for one value of a field of the body. Write them as
`{Rule, {Field, Value, OtherRule}}`. The rules in `ir.json` come from what the API does with the
same request twice. If you are not sure about a new operation, use `if_refused`.

A `delete` without a body can answer 404 with the code `NOT_FOUND` after an unclear failure. An
earlier attempt of the call then deleted the object, so the function returns `ok`. A 404 to the
first attempt is an error.

## The test

`permitio_fixture` starts a local server and a client for it, with the scope `p` and `e`. Check the
request that arrives and the result, with a key that needs encoding:

```erlang
-module(permitio_users_tests).
-moduledoc false.
-include_lib("eunit/include/eunit.hrl").

update_clears_a_field_test() ->
    permitio_fixture:run([{reply, 200, user(~"a b")}], fun(Client, Stub) ->
        {ok, User} = permitio_users:update(Client, ~"a b", #{
            first_name => ~"Ann", last_name => null
        }),
        ?assertMatch(#{key := ~"a b", last_name := null}, User),
        ?assertEqual(
            [
                {~"PATCH", ~"/v2/facts/p/e/users/a%20b", #{
                    ~"first_name" => ~"Ann", ~"last_name" => null
                }}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

update_refuses_a_misspelled_field_test() ->
    permitio_fixture:run([], fun(Client, _) ->
        {error, #{kind := invalid_argument, message := Message}} =
            permitio_users:update(Client, ~"a", #{frist_name => ~"Ann"}),
        ?assertEqual(~"update_user: update has no field frist_name", Message)
    end).

user(Key) ->
    #{
        key => Key,
        id => ~"1",
        organization_id => ~"o",
        project_id => ~"p",
        environment_id => ~"e",
        created_at => ~"2026-01-02T03:04:05Z",
        updated_at => ~"2026-01-02T03:04:05Z"
    }.
```

The wire cases in `api-specs/conformance` check the request, the reply and the error of every
operation, with the same data for each Permit SDK. `permitio_conformance_tests` plays them against
the stub server of the spec kit, which needs Python 3.11 or later. It also fails if the test module
of the service does not call the function. Beside this call, the test of a service only needs what
the cases cannot show: arguments that are refused, a resend rule of its own,
`permitio:wait_for_sync/2`, an iterator over two pages, and credentials that a reply repeats.

```sh
rebar3 eunit --module=permitio_users_tests
CASES=users rebar3 eunit --module=permitio_conformance_tests
CASES=users.get/keys rebar3 eunit --module=permitio_conformance_tests
```

The second line plays all cases of one service, and the third one a single case. If a case fails,
search the folder for its ID and read it. Never change a case to make it pass: all SDKs have the
same ones. `test/permitio_dispatcher.erl` turns a case into a call. It finds the module, the
function and the arguments with `ir.json`, so a new operation needs a change there only if it breaks
a rule above.

## Before you commit

1. For a new operation, change the [spec kit](../api-specs/README.md) first, and in every SDK in the
   same way. Then write the models again.
2. Add a call to the example of the service in `examples/`. A new service needs a new file with the
   function `run/1`, which gets a client. `permitio_examples_tests` runs it.
3. Run `escript tools/api_snapshot.escript write` with OTP 29, and read the difference of
   `api/permitio.txt`. A line that changed or that is gone can break the code of a user.
4. Run `rebar3 fmt --write`, `rebar3 as strict compile`, `rebar3 xref`, `rebar3 dialyzer`, the tests
   above, and `rebar3 eunit --module=permitio_source_tests`, which checks the rules for the code.
