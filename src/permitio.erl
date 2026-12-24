-module(permitio).
-moduledoc """
The client for Permit.io, and the types that all modules share.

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

Calls run in the process that makes them, so the client is no bottleneck. Each call in progress uses
one connection, and there is no limit for their number.

No function throws for a problem with a request or a reply. It returns `{error, Error}`, see
`t:error/0`.
""".

-export([start_link/1, child_spec/1, stop/1]).
-export([with_timeout/2, with_scope/2, with_scope/3, wait_for_sync/2]).
-export([get_scope/1, reveal/1]).
-export_type([client/0, view/0, options/0, sync_wait/0, scope/0]).
-export_type([error/0, error_kind/0, error_field/0, hidden/1, json/0]).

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
- `api_timeout`, `pdp_timeout`: the same for the calls to one of the servers.
- `max_retries`: how often a failed request is sent again. Default: 3. 0 turns this off.
- `max_backoff`: the longest wait in milliseconds before a request is sent again. Default: 5000. The
  header `Retry-After` of a reply can ask for a longer one.
- `scope`: the project and the environment of all calls, as keys or IDs. Default: those of the API
  key.
- `default_tenant`: the tenant of a resource that names none. Default: `~"default"`. With `none`,
  each resource must name its tenant.
- `context`: goes with every check. The context of a check is merged into it and wins.
- `facts_via_pdp`: sends changes of users, tenants, role assignments and resource instances through
  the PDP. Only the PDP container serves them. Default: `false`.
- `wait_for_sync`: with `facts_via_pdp`, how long the PDP waits until it has a change. Default: the
  PDP decides.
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
Without either, the PDP decides.
""".
-type sync_wait() :: non_neg_integer() | {non_neg_integer(), ignore | fail}.

-doc "A project and an environment, as keys or IDs. The scope of an API key can be without them.".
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

No field holds the API key. A minor version can add fields.
""".
-type error() :: #{
    kind := error_kind(),
    operation := binary(),
    message := binary(),
    status => 100..999,
    code => binary(),
    detail => binary(),
    request_id => binary(),
    fields => [error_field()],
    additional_info => json(),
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

-doc "A field that the API refused. `location` is like `~\"body.key\"`.".
-type error_field() :: #{location := binary(), message := binary(), type => binary()}.

-doc """
A credential or personal data in a reply. No print, log or crash report shows the value.

Call it to read the value: `Email()`. `reveal/1` opens all of them in a reply. A hidden value can go
into a request as it is.

Do not store it, and do not send it to another node: once a changed version of this package was
loaded, calling an old hidden value can fail. Store what `reveal/1` returns.
""".
-type hidden(Value) :: fun(() -> Value).

-doc "A JSON value in a reply. The names in its objects are binaries.".
-type json() :: null | boolean() | number() | binary() | [json()] | #{binary() => json()}.

-doc """
Starts a client and links it to the calling process.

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

The client needs the option `facts_via_pdp`. The wait is added to the time limit of the call. A call
that the PDP cannot wait for is refused.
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
