-module(permitio_proxy_configs).
-moduledoc """
The proxy configs of an environment. A proxy config has the credential that the Permit proxy adds to
the requests it sends on to a backend service, and the rules that map a request to a resource and an
action.

```erlang
{ok, _} = permitio_proxy_configs:create(my_permit, #{
    key => ~"reports",
    name => ~"Reports",
    secret => {bearer, Token},
    mapping_rules => [
        #{
            http_method => ~"get",
            url => ~"https://reports.example.com/documents",
            resource => ~"document",
            action => ~"read"
        }
    ]
}).
```

A function for one proxy config takes its key or ID.

No print or log shows the credential in a reply, nor the headers of its mapping rules. Open them
with `permitio:reveal/1`. If the API key of the client cannot change proxy configs, the API gives
the text `********` in place of the credential.
""".

-export([list/1, list/2, all/1, all/2, get/2, create/2, update/3, delete/2]).
-export_type([secret/0, list_options/0]).

-doc """
The credential that the Permit proxy adds to a request, so that the service accepts it.

- `{bearer, Token}`: a bearer token.
- `{basic, User, Password}`: a user name and a password. The user name cannot have a colon.
- `{headers, Headers}`: headers by name.

It also gives the proxy config its `auth_mechanism`, which is `Bearer`, `Basic` or `Headers`. So
leave that field out.

A blank credential is refused: a blank token, a blank user name with a blank password, no headers,
or a header with a blank value. A user name or a password alone works.

A reply has the text or the map of the API: the token, `user:password`, or the headers. A request
can have this form too. A map is the same as `{headers, Headers}`. A text does not say if it is a
token or a user name and a password. To create a proxy config with a text that has a colon, also
give the `auth_mechanism` that was read with it.

The API keeps the stored credential if an update has the text `********`, which it gave in place of
it.
""".
-type secret() ::
    {bearer, binary()}
    | {basic, User :: binary(), Password :: binary()}
    | {headers, #{binary() => binary()}}
    | binary()
    | #{binary() => binary()}.

-doc """
The options of `list/2` and `all/2`. All can be left out.

- `page`: the number of the page, from 1. `all/2` starts there. Default: 1.
- `per_page`: how many proxy configs a page has, at most 100. Default: 30, and 100 for `all/2`.
""".
-type list_options() :: #{
    page => pos_integer(),
    per_page => pos_integer()
}.

%% The API gives this in place of a credential, and keeps the stored one if it gets this.
-define(MASK, ~"********").
-define(SCHEME, ~"(?i)^\\s*(?:bearer|basic|token)\\s").
-define(SHORTEST_IN_A_RULE, 8).

-doc "Returns the first page of the proxy configs, as `list/2` does.".
-spec list(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:proxy_config_read())} | {error, permitio:error()}.
list(Client) ->
    list(Client, #{}).

-doc "Returns one page of the proxy configs. The counts of the page are `null`.".
-spec list(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:proxy_config_read())} | {error, permitio:error()}.
list(Client, Options) ->
    permitio_call:page(Client, list_request(Options)).

-doc "Returns an iterator over all proxy configs. Read it with `m:permitio_pages`.".
-spec all(permitio:client()) -> permitio_pages:iterator(permitio_models:proxy_config_read()).
all(Client) ->
    all(Client, #{}).

-doc """
Returns an iterator over all proxy configs, from the page that the options name. Read it with
`m:permitio_pages`.

A wrong option is an error of the first page.
""".
-spec all(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:proxy_config_read()).
all(Client, Options) ->
    permitio_call:all(Client, list_request(Options)).

list_request(Options) ->
    #{
        operation => ~"list_proxy_configs",
        method => get,
        path => ~"/v2/facts/{proj_id}/{env_id}/proxy_configs",
        options => {[], Options},
        reply => {model, proxy_config_read}
    }.

-doc """
Returns a proxy config. The kind of the error is `not_found` if there is no such proxy config.
""".
-spec get(permitio:client(), ProxyConfig :: binary()) ->
    {ok, permitio_models:proxy_config_read()} | {error, permitio:error()}.
get(Client, ProxyConfig) ->
    permitio_call:run(Client, #{
        operation => ~"get_proxy_config",
        method => get,
        path => ~"/v2/facts/{proj_id}/{env_id}/proxy_configs/{proxy_config_id}",
        args => #{proxy_config_id => ProxyConfig},
        reply => {model, proxy_config_read}
    }).

-doc """
Creates a proxy config, and returns it.

The `secret` also sets the `auth_mechanism`: see `t:secret/0`. For a proxy config without a
credential, set both to `null`.

The API also creates the resources, actions and attributes that the mapping rules name and the
environment does not have. `update/3` does not.

The kind of the error is:

- `conflict` if there is already a proxy config with this key.
- `forbidden` if the API key may not create proxy configs, or a policy guard protects the
  environment.
- `validation` if the API does not accept a value.
""".
-spec create(permitio:client(), permitio_models:proxy_config_create()) ->
    {ok, permitio_models:proxy_config_read()} | {error, permitio:error()}.
create(Client, ProxyConfig) ->
    permitio_call:run(Client, #{
        operation => ~"create_proxy_config",
        method => post,
        path => ~"/v2/facts/{proj_id}/{env_id}/proxy_configs",
        body => fun(_) -> body({model, proxy_config_create}, ProxyConfig, ~"proxy_config") end,
        check => fun says_the_mechanism/1,
        secrets => fun secrets/1,
        reply => {model, proxy_config_read}
    }).

-doc """
Changes a proxy config, and returns the proxy config after the change.

What the map leaves out stays as it is. A new `secret` also changes the `auth_mechanism` to its own.
To remove the credential, set both to `null`.

A mapping rule replaces the rule with the same URL and HTTP method, or is added if there is none. A
rule with `should_delete` removes that rule. The proxy config keeps its other rules. If it has
several rules with the same URL and HTTP method, such as for different headers, an update with any
mapping rule keeps only the last of them.

The kind of the error is:

- `forbidden` if the API key may not change proxy configs, or a policy guard protects the
  environment.
- `not_found` if there is no such proxy config.
- `validation` if the API does not accept a value.
""".
-spec update(permitio:client(), ProxyConfig :: binary(), permitio_models:proxy_config_update()) ->
    {ok, permitio_models:proxy_config_read()} | {error, permitio:error()}.
update(Client, ProxyConfig, Update) ->
    permitio_call:run(Client, #{
        operation => ~"update_proxy_config",
        method => patch,
        path => ~"/v2/facts/{proj_id}/{env_id}/proxy_configs/{proxy_config_id}",
        args => #{proxy_config_id => ProxyConfig},
        body => fun(_) -> body({model, proxy_config_update}, Update, ~"update") end,
        secrets => fun secrets/1,
        reply => {model, proxy_config_read}
    }).

-doc """
Deletes a proxy config.

The kind of the error is:

- `forbidden` if the API key may not delete proxy configs, or a policy guard protects the
  environment.
- `not_found` if there is no such proxy config. If the call was sent again after a failure, a proxy
  config that is gone by then counts as deleted.
""".
-spec delete(permitio:client(), ProxyConfig :: binary()) -> ok | {error, permitio:error()}.
delete(Client, ProxyConfig) ->
    permitio_call:run(Client, #{
        operation => ~"delete_proxy_config",
        method => delete,
        path => ~"/v2/facts/{proj_id}/{env_id}/proxy_configs/{proxy_config_id}",
        args => #{proxy_config_id => ProxyConfig}
    }).

%% The credential

body(Type, Given, Name) ->
    Config = with_mechanism(permitio_hidden:reveal(Given), Name),
    Json = permitio_codec:to_json(Type, Config, Name),
    _ = has_a_credential(Json, permitio_codec:at(Name, secret)),
    Json.

%% With an empty secret, the proxy would call the service without a credential.
has_a_credential(#{~"secret" := #{} = Headers}, Path) ->
    map_size(Headers) > 0 orelse no_credential(Path, ~"has no headers"),
    not lists:any(fun permitio_codec:is_blank/1, maps:values(Headers)) orelse
        no_credential(Path, ~"has a header without a value");
%% Some services take a key as the user name or as the password alone.
has_a_credential(#{~"secret" := Text, ~"auth_mechanism" := ~"Basic"}, Path) when is_binary(Text) ->
    not permitio_codec:is_blank(binary:replace(Text, ~":", ~"")) orelse
        no_credential(Path, ~"is blank");
has_a_credential(#{~"secret" := Text}, Path) when is_binary(Text) ->
    not permitio_codec:is_blank(Text) orelse no_credential(Path, ~"is blank");
has_a_credential(_, _) ->
    true.

-spec no_credential(Path :: iodata(), Problem :: binary()) -> no_return().
no_credential(Path, Problem) ->
    permitio_codec:refuse(Path, [
        Problem, ~". For no credential, set secret and auth_mechanism to null"
    ]).

with_mechanism(#{secret := Given} = Config, Name) ->
    case credential(Given, permitio_codec:at(Name, secret)) of
        {Secret, any} ->
            Config#{secret := Secret};
        {Secret, Needed} ->
            Config#{secret := Secret, auth_mechanism => mechanism(Config, Needed, Name)}
    end;
with_mechanism(Config, _) ->
    Config.

%% What the API takes, and the mechanism that belongs to it.
credential({bearer, ?MASK}, _) ->
    {?MASK, any};
credential({bearer, Token}, Path) ->
    {permitio_codec:text(Token, Path), ~"Bearer"};
credential({basic, User, Password}, Path) ->
    Name = permitio_codec:text(User, Path),
    binary:match(Name, ~":") =:= nomatch orelse
        permitio_codec:refuse(
            Path, ~"has a colon in the user name. Basic auth allows it only in the password"
        ),
    {<<Name/binary, ":", (permitio_codec:text(Password, Path))/binary>>, ~"Basic"};
credential({headers, #{} = Headers}, _) ->
    {Headers, ~"Headers"};
credential(Wrong, Path) when is_tuple(Wrong) ->
    permitio_codec:refuse(
        Path, ~"must be {bearer, Token}, {basic, User, Password} or {headers, Headers}"
    );
credential(#{} = Headers, _) ->
    {Headers, ~"Headers"};
credential(Text, _) ->
    {Text, any}.

%% The API can know more mechanisms than this version, so such a one is sent as it is.
mechanism(Config, Needed, Name) ->
    Given = maps:get(auth_mechanism, Config, Needed),
    lists:member(Given, [null, ~"Bearer", ~"Basic", ~"Headers"] -- [Needed]) andalso
        permitio_codec:refuse(permitio_codec:at(Name, auth_mechanism), [
            ~"is not ", Needed, ~", which the secret needs. Leave it out"
        ]),
    Given.

%% Without an auth mechanism, the API takes any text for a bearer token.
says_the_mechanism(#{~"secret" := Text} = Json) when
    is_binary(Text), not is_map_key(~"auth_mechanism", Json)
->
    binary:match(Text, ~":") =:= nomatch orelse
        permitio_codec:refuse(~"proxy_config.secret", [
            ~"has a colon, so it can be a token or a user name and a password. ",
            ~"Set the auth_mechanism too, or use {bearer, Token} or {basic, User, Password}"
        ]);
says_the_mechanism(_) ->
    true.

%% What an error of the API could repeat. permitio_redact also finds the `x` of `Bearer x`.
secrets(Json) ->
    texts(maps:get(~"secret", Json, null)) ++
        [
            Secret
         || #{~"headers" := Headers} <- maps:get(~"mapping_rules", Json, []),
            Value <- maps:values(Headers),
            Secret <- in_a_rule(Value)
        ].

texts(null) ->
    [];
texts(#{} = Headers) ->
    maps:values(Headers);
texts(Text) ->
    case binary:split(Text, ~":") of
        [_] -> [Text];
        %% Basic auth sends both in Base64.
        [_, Password] -> [Text, Password, base64:encode(Text)]
    end.

%% Most headers of a rule are ordinary text, and to replace a `1` would garble other words. So the
%% `1` of `Bearer 1` is replaced only together with its scheme.
in_a_rule(Value) ->
    Bare = re:replace(Value, ?SCHEME, ~"", [unicode, {return, binary}]),
    case {is_long(Value), is_long(Bare)} of
        {true, true} -> [Value];
        {true, false} -> [{whole, Value}];
        {false, false} -> []
    end.

is_long(Text) ->
    string:length(string:trim(Text)) >= ?SHORTEST_IN_A_RULE.
