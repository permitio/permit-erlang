-module(permitio_config).
-moduledoc false.
%% Turns the options and the environment into the settings of a client. No text of an error quotes
%% what the caller gave.

-export([read/1, warnings/1, version/0]).
-export([time/2, sync_wait/2, scope/2, is_credential/1]).
-export_type([server/0, settings/0, endpoints/0, sync_wait/0]).

%% What a call and a message have to know about a server.
-type server() :: #{
    kind := api | pdp,
    %% Scheme, host and port, for messages.
    url := binary(),
    %% The header Host.
    host := binary(),
    path := binary(),
    is_cloud := boolean(),
    is_loopback := boolean()
}.

%% The policy is `default` if the caller named none.
-type sync_wait() :: {Ms :: non_neg_integer(), ignore | fail | default}.
-type settings() :: #{
    %% The API key, to take it out of texts. Made at the start, so that no call opens the key.
    secrets := permitio_redact:secrets(),
    api := server(),
    pdp := server(),
    timeouts := #{api := pos_integer(), pdp := pos_integer()},
    max_retries := non_neg_integer(),
    max_backoff := non_neg_integer(),
    scope := none | permitio:scope(),
    default_tenant := binary() | none,
    context := permitio_hidden:hidden(#{binary() => permitio_json:json()}),
    facts_via_pdp := boolean(),
    wait_for_sync := none | sync_wait(),
    logger := fun((logger:level(), map()) -> term()) | none
}.
%% What only the connections have to know.
-type endpoints() :: #{api := permitio_http:endpoint(), pdp := permitio_http:endpoint()}.

-define(VERSION, ~"1.0.0-rc.1").
%% 30 days. The VM cannot wait longer than 49 days in one `receive`.
-define(LONGEST_TIME, 2592000000).
-define(LONGEST_BACKOFF, 3600000).
-define(CLOUD_PDP, "cloudpdp.api.permit.io").
-define(NO_KEY, "there is no API key. Give the option api_key, or set PERMIT_API_KEY").
%% A name, and not an address in a short form such as 127.1.
-define(HOST_NAME, ~"^(?:[a-z0-9_-]+\\.)*(?![0-9]+\\.?$)[a-z0-9_-]+\\.?$").
%% An empty or a dot segment, also escaped, and a percent sign that escapes nothing.
-define(WRONG_PATH, ~"/(?:\\.|%2e){0,2}(?:/|$)|%(?![0-9a-f]{2})").
-define(OPTIONS, [
    api_key,
    name,
    api_url,
    pdp_url,
    timeout,
    api_timeout,
    pdp_timeout,
    max_retries,
    max_backoff,
    scope,
    default_tenant,
    context,
    facts_via_pdp,
    wait_for_sync,
    ca_file,
    api_proxy,
    pdp_proxy,
    logger
]).

-spec version() -> binary().
version() -> ?VERSION.

%% The name is a list, because it can be left out. Throws {invalid_argument, Text}.
-spec read(term()) -> {settings(), endpoints(), [Name :: atom()]}.
read(Given) ->
    Options = permitio_hidden:reveal(Given),
    is_map(Options) orelse permitio_codec:refuse(~"the options", ~"must be a map"),
    permitio_codec:known(?OPTIONS, Options, ~"the map of options"),
    Key = key(value(api_key, Options, "PERMIT_API_KEY", none)),
    {Api, ApiPoint} = api(Options),
    {Pdp, PdpPoint} = pdp(Options),
    Timeout = time(maps:get(timeout, Options, 30000), option(timeout)),
    Settings = #{
        secrets => permitio_redact:key(Key),
        api => Api,
        pdp => Pdp,
        timeouts => #{
            api => time(maps:get(api_timeout, Options, Timeout), option(api_timeout)),
            pdp => time(maps:get(pdp_timeout, Options, Timeout), option(pdp_timeout))
        },
        max_retries => from_zero(max_retries, Options, 3),
        max_backoff => min(?LONGEST_BACKOFF, from_zero(max_backoff, Options, 5000)),
        scope => given_scope(Options),
        default_tenant => default_tenant(Options),
        context => permitio_hidden:wrap(context(Options)),
        facts_via_pdp => facts_via_pdp(Options),
        wait_for_sync => given_wait(Options),
        logger => logger(Options)
    },
    Shared = #{key => Key, tls => tls(Options, [ApiPoint, PdpPoint])},
    Endpoints = #{api => maps:merge(ApiPoint, Shared), pdp => maps:merge(PdpPoint, Shared)},
    {Settings, Endpoints, name(Options)}.

%% What an operator should know, and what is no error.
-spec warnings(settings()) -> [binary()].
warnings(#{api := Api, pdp := Pdp, facts_via_pdp := ViaPdp}) ->
    lists:append([
        case Api of
            #{url := <<"http:", _/binary>>, is_loopback := false} ->
                [~"The API URL uses http, so the API key is sent without encryption"];
            #{} ->
                []
        end,
        case Pdp of
            #{is_cloud := true} when ViaPdp ->
                [
                    <<"Facts go through the PDP, and the cloud PDP does not serve them. ",
                        "Use the URL of a PDP container">>
                ];
            #{} ->
                []
        end
    ]).

option(Name) ->
    [~"the option ", atom_to_binary(Name)].

-spec refuse(atom(), iodata()) -> no_return().
refuse(Name, Problem) ->
    permitio_codec:refuse(option(Name), Problem).

%% An option, else the variable if it is not empty, else the default. With its name for a message.
value(Name, Options, Variable, Default) ->
    case {Options, os:getenv(Variable, "")} of
        {#{Name := Value}, _} -> {Value, option(Name)};
        {_, ""} -> {Default, Variable};
        {_, Value} -> {Value, Variable}
    end.

key({none, _}) ->
    throw({invalid_argument, <<?NO_KEY>>});
key({Value, Source}) ->
    Key = characters(Value, Source),
    Key =/= ~"" orelse permitio_codec:refuse(Source, ~"is empty"),
    is_credential(Key) orelse
        permitio_codec:refuse(
            Source, ~"has a space, a line break or another character that no key has"
        ),
    permitio_hidden:wrap(Key).

%% Whether a header can hold the text as a credential.
-spec is_credential(binary()) -> boolean().
is_credential(Text) ->
    re:run(Text, ~"^[!-~]+$", [{capture, none}, dollar_endonly]) =:= match.

%% These options can also be strings, because os:getenv/1 returns one.
characters(Value, Source) ->
    try unicode:characters_to_binary(Value) of
        Text when is_binary(Text) -> Text;
        _ -> permitio_codec:refuse(Source, ~"is not valid UTF-8")
    catch
        error:badarg -> permitio_codec:refuse(Source, ~"must be text")
    end.

%% Servers

api(Options) ->
    Url = value(api_url, Options, "PERMIT_API_URL", ~"https://api.permit.io"),
    server(api, url(Url), maps:with([api_proxy], Options)).

pdp(Options) ->
    Url = value(pdp_url, Options, "PERMIT_PDP_URL", ~"http://localhost:7766"),
    server(pdp, url(Url), maps:with([pdp_proxy], Options)).

server(Kind, #{scheme := Scheme, host := Host, port := Port, path := Path} = Url, Proxies) ->
    Address = [shown(Host), [[$:, integer_to_binary(Port)] || Port =/= default_port(Scheme)]],
    Server = #{
        kind => Kind,
        url => iolist_to_binary([atom_to_binary(Scheme), ~"://", Address]),
        host => iolist_to_binary(Address),
        path => Path,
        is_cloud => Host =:= ?CLOUD_PDP orelse Host =:= ?CLOUD_PDP ".",
        is_loopback => is_loopback(Host)
    },
    Proxy = #{proxy => proxy(Name, Value, Url) || Name := Value <- Proxies},
    {Server, maps:merge(maps:with([scheme, host, port], Url), Proxy)}.

shown(Host) when is_list(Host) -> Host;
shown(Ip) when tuple_size(Ip) =:= 8 -> [$[, inet:ntoa(Ip), $]];
shown(Ip) -> inet:ntoa(Ip).

default_port(https) -> 443;
default_port(http) -> 80.

is_loopback("localhost") -> true;
is_loopback({127, _, _, _}) -> true;
is_loopback({0, 0, 0, 0, 0, 0, 0, 1}) -> true;
is_loopback(_) -> false.

%% With an address, `ssl` would compare the certificate with the address of the proxy.
proxy(Name, _, #{scheme := http}) ->
    refuse(
        Name,
        ~"needs an https: URL of the server, because a proxy can read what goes over http:"
    );
proxy(Name, _, #{host := Ip}) when is_tuple(Ip) ->
    refuse(Name, ~"needs a URL of the server with a host name, and not with an IP address");
proxy(Name, Value, _) ->
    case url({Value, option(Name)}) of
        #{scheme := http, path := ~"", host := Host, port := Port} -> {Host, Port};
        #{} -> refuse(Name, ~"must be like http://proxy.example.com:3128")
    end.

url({Value, Source}) ->
    Text = characters(Value, Source),
    maybe
        true ?= is_credential(Text),
        #{scheme := Scheme, host := Host} = Parts ?= uri_string:parse(Text),
        [] ?= maps:keys(maps:without([scheme, host, port, path], Parts)),
        {ok, Known} ?= scheme(string:lowercase(Scheme)),
        {ok, Address} ?= address(string:lowercase(binary_to_list(Host))),
        Port = port(Parts, Known),
        true ?= Port > 0 andalso Port < 65536,
        Path = string:trim(maps:get(path, Parts), trailing, "/"),
        nomatch ?= re:run(Path, ?WRONG_PATH, [caseless, {capture, none}]),
        #{scheme => Known, host => Address, port => Port, path => Path}
    else
        _ ->
            permitio_codec:refuse(Source, [
                ~"must be a URL such as https://permit.example.com, without a user, a query or ",
                ~"a fragment"
            ])
    end.

%% `undefined`: the text ends with a colon.
port(#{port := Port}, _) when Port =/= undefined -> Port;
port(_, Scheme) -> default_port(Scheme).

scheme(~"https") -> {ok, https};
scheme(~"http") -> {ok, http};
scheme(_) -> error.

address(Host) ->
    case inet:parse_strict_address(Host) of
        {ok, Ip} ->
            {ok, Ip};
        {error, einval} ->
            case re:run(Host, ?HOST_NAME, [{capture, none}, dollar_endonly]) of
                match -> {ok, Host};
                nomatch -> error
            end
    end.

%% The list of the system stays in one place of the VM and is not copied for each connection.
tls(Options, Points) ->
    IsUsed = lists:any(fun(#{scheme := Scheme}) -> Scheme =:= https end, Points),
    IsUsed andalso not is_running(ssl) andalso
        throw(
            {invalid_argument,
                ~"the application ssl is not running. Start the application permitio first"}
        ),
    case Options of
        #{ca_file := File} -> [{cacerts, certificates(File)}];
        #{} when IsUsed -> [{cacerts, system_certificates()}];
        #{} -> []
    end.

is_running(Application) ->
    lists:keymember(Application, 1, application:which_applications()).

certificates(File) when is_list(File); is_binary(File) ->
    case file:read_file(File) of
        {ok, Text} ->
            case decoded(Text) of
                [] -> refuse(ca_file, ~"must be a file with certificates in the format PEM");
                Certificates -> Certificates
            end;
        {error, Reason} ->
            refuse(ca_file, [~"cannot be read: ", file:format_error(Reason)])
    end;
certificates(_) ->
    refuse(ca_file, ~"must be the name of a file").

%% None if one of them is broken or cut.
decoded(Text) ->
    try
        [
            begin
                _ = public_key:pkix_decode_cert(Der, plain),
                Der
            end
         || {'Certificate', Der, not_encrypted} <- public_key:pem_decode(Text)
        ]
    catch
        error:_ -> []
    end.

system_certificates() ->
    try
        public_key:cacerts_get()
    catch
        error:_ -> refuse(ca_file, ~"is needed, because this system has no list of certificates")
    end.

%% Limits

%% A length of time in milliseconds. A longer one than 30 days counts as 30 days.
-spec time(term(), Name :: iodata()) -> pos_integer().
time(Value, _) when is_integer(Value), Value > 0 ->
    min(Value, ?LONGEST_TIME);
time(_, Name) ->
    permitio_codec:refuse(Name, ~"must be a positive number of milliseconds").

from_zero(Name, Options, Default) ->
    case maps:get(Name, Options, Default) of
        Value when is_integer(Value), Value >= 0 -> Value;
        _ -> refuse(Name, ~"must be an integer from 0")
    end.

%% Facts through the PDP

facts_via_pdp(#{facts_via_pdp := Value}) when not is_boolean(Value) ->
    refuse(facts_via_pdp, ~"must be true or false");
facts_via_pdp(Options) ->
    maps:get(facts_via_pdp, Options, false).

given_wait(#{wait_for_sync := _} = Options) when
    not is_map_key(facts_via_pdp, Options);
    map_get(facts_via_pdp, Options) =:= false
->
    refuse(wait_for_sync, ~"needs the option facts_via_pdp, because only the PDP container waits");
given_wait(#{wait_for_sync := Wait}) ->
    sync_wait(Wait, option(wait_for_sync));
given_wait(_) ->
    none.

-spec sync_wait(term(), Name :: iodata()) -> sync_wait().
sync_wait({Wait, Policy}, _) when
    is_integer(Wait), Wait >= 0, (Policy =:= ignore orelse Policy =:= fail)
->
    {min(Wait, ?LONGEST_TIME), Policy};
sync_wait(Wait, _) when is_integer(Wait), Wait >= 0 ->
    {min(Wait, ?LONGEST_TIME), default};
sync_wait(_, Name) ->
    permitio_codec:refuse(
        Name, ~"must be a number of milliseconds, alone or as {Wait, ignore} or {Wait, fail}"
    ).

%% What a call uses

given_scope(#{scope := Scope}) -> scope(Scope, option(scope));
given_scope(_) -> none.

%% A map with a project, and with an environment if there is one. Both go into paths.
-spec scope(term(), Name :: iodata()) -> permitio:scope().
scope(Scope, Name) ->
    permitio_codec:known([project, environment], Scope, Name),
    is_map_key(project, Scope) orelse permitio_codec:refuse(Name, ~"needs the field project"),
    maps:merge(
        #{environment => null},
        #{
            Part => permitio_url:check([Name, $., atom_to_binary(Part)], Value, strict)
         || Part := Value <- Scope
        }
    ).

default_tenant(#{default_tenant := none}) ->
    none;
default_tenant(#{default_tenant := Tenant}) ->
    Name = option(default_tenant),
    permitio_codec:not_blank(permitio_codec:text(Tenant, Name), Name);
default_tenant(_) ->
    ~"default".

context(#{context := Context}) when is_map(Context) ->
    permitio_codec:free(Context, option(context));
context(#{context := _}) ->
    refuse(context, ~"must be a map");
context(_) ->
    #{}.

logger(#{logger := Logger}) when is_function(Logger, 2) ->
    Logger;
logger(#{logger := _}) ->
    refuse(logger, ~"must be a function of a level and a report, such as fun logger:log/2");
logger(_) ->
    none.

%% A lookup that found nothing gives one of these atoms, and it must not become a name.
name(#{name := Unset}) when Unset =:= undefined; Unset =:= null; Unset =:= nil ->
    refuse(name, ~"is not set. Leave it out");
name(#{name := Name}) when is_atom(Name) ->
    [Name];
name(#{name := _}) ->
    refuse(name, ~"must be an atom");
name(_) ->
    [].
