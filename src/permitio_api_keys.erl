-module(permitio_api_keys).
-moduledoc """
The API keys of the organization.

```erlang
{ok, #{secret := Secret}} =
    permitio_api_keys:get_environment_key(my_permit, ~"shop", ~"staging"),
{ok, Staging} = permitio:start_link(#{api_key => Secret}).
```

To read, create, delete or rotate a key, the client needs an API key with admin access to the
organization, the project or the environment that the key is for. `list/2` and
`get_environment_key/3` say what they need. The scope of the client does not matter here.

No print or log shows the secret of a key. Call it to read it, as `Secret()`, or open the whole
reply with `permitio:reveal/1`.
""".

-export([list/1, list/2, all/1, all/2, get/2, get_environment_key/3]).
-export([create/2, delete/2, rotate_secret/2]).
-export_type([list_options/0]).

-doc """
The options of `list/2` and `all/2`. All can be left out.

- `object_type`: only the keys of one level: `~"org"`, `~"project"` or `~"env"`. A key of the level
  `~"env"` acts on one environment.
- `proj_id`: only the keys that act on this project or on an environment of it. It is the ID of the
  project. The API does not find a project by its key here.
- `page`: the number of the page, from 1. `all/2` starts there. Default: 1.
- `per_page`: how many keys a page has, at most 100. Default: 30, and 100 for `all/2`.
""".
-type list_options() :: #{
    object_type => permitio_models:api_key_object_type(),
    proj_id => binary(),
    page => pos_integer(),
    per_page => pos_integer()
}.

-define(FILTERS, [{object_type, text}, {proj_id, text}]).

-doc "Returns the first page of the API keys, as `list/2` does.".
-spec list(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:api_key_read())} | {error, permitio:error()}.
list(Client) ->
    list(Client, #{}).

-doc """
Returns one page of the API keys that the options select, without their secrets. `get/2` returns the
secret of a key.

This needs an API key of the organization with admin access.
""".
-spec list(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:api_key_read())} | {error, permitio:error()}.
list(Client, Options) ->
    permitio_call:page(Client, list_request(Options)).

-doc """
Returns an iterator over all API keys, without their secrets. Read it with `m:permitio_pages`.
""".
-spec all(permitio:client()) -> permitio_pages:iterator(permitio_models:api_key_read()).
all(Client) ->
    all(Client, #{}).

-doc """
Returns an iterator over all API keys that the options select, without their secrets. Read it with
`m:permitio_pages`.

A wrong option is an error of the first page.
""".
-spec all(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:api_key_read()).
all(Client, Options) ->
    permitio_call:all(Client, list_request(Options)).

list_request(Options) ->
    #{
        operation => ~"list_api_keys",
        method => get,
        path => ~"/v2/api-key",
        options => {?FILTERS, Options},
        reply => {model, api_key_read}
    }.

-doc """
Returns an API key with its secret. `ApiKeyId` is the `id` of the key, as `list/2` returns it, and
not the secret. The kind of the error is `not_found` if there is no such key.
""".
-spec get(permitio:client(), ApiKeyId :: binary()) ->
    {ok, permitio_models:api_key_read()} | {error, permitio:error()}.
get(Client, ApiKeyId) ->
    permitio_call:run(Client, #{
        operation => ~"get_api_key",
        method => get,
        path => ~"/v2/api-key/{api_key_id}",
        args => #{api_key_id => ApiKeyId},
        %% That path has the scope of the key of the client.
        check => fun(_) ->
            permitio_codec:to_json(string, ApiKeyId, ~"api_key_id") =/= ~"scope" orelse
                permitio_codec:refuse(
                    ~"api_key_id", ~"is scope, which is no key. Use the ID of an API key"
                )
        end,
        reply => {model, api_key_read}
    }).

-doc """
Returns the API key of an environment with its secret. A PDP of the environment uses this key.

The project and the environment are given by their keys or IDs. The client needs an API key with
write or admin access to the environment. The kind of the error is `not_found` if there is no such
project or environment.
""".
-spec get_environment_key(permitio:client(), Project :: binary(), Environment :: binary()) ->
    {ok, permitio_models:api_key_read()} | {error, permitio:error()}.
get_environment_key(Client, Project, Environment) ->
    permitio_call:run(Client, #{
        operation => ~"get_environment_api_key",
        method => get,
        path => ~"/v2/api-key/{proj_id}/{env_id}",
        args => #{proj_id => Project, env_id => Environment},
        reply => {model, api_key_read}
    }).

-doc "Creates an API key, and returns it with its secret.".
-spec create(permitio:client(), permitio_models:api_key_create()) ->
    {ok, permitio_models:api_key_read()} | {error, permitio:error()}.
create(Client, ApiKey) ->
    permitio_call:run(Client, #{
        operation => ~"create_api_key",
        method => post,
        path => ~"/v2/api-key",
        body => {{model, api_key_create}, ~"api_key", ApiKey},
        reply => {model, api_key_read}
    }).

-doc """
Deletes an API key, which is given by its `id`. Every client and PDP that uses the key loses access.

The kind of the error is:

- `forbidden` if the API does not allow deleting the key, such as the key of an environment that
  `get_environment_key/3` returns.
- `not_found` if there is no such key. If the call was sent again after a failure, a key that is
  gone by then counts as deleted.
""".
-spec delete(permitio:client(), ApiKeyId :: binary()) -> ok | {error, permitio:error()}.
delete(Client, ApiKeyId) ->
    permitio_call:run(Client, #{
        operation => ~"delete_api_key",
        method => delete,
        path => ~"/v2/api-key/{api_key_id}",
        args => #{api_key_id => ApiKeyId}
    }).

-doc """
Gives an API key a new secret, and revokes the old one. The key is given by its `id`. Returns the
key with its new secret. A client that uses the key has to be started again with the new secret.

The request is sent only once, also if the option `max_retries` of the client allows more, because
each rotation revokes the secret of the one before. After an error of the kind `connection`,
`timeout`, `server` or `unexpected_response` the key can have a new secret, which `get/2` returns.
If this client uses the key itself, its old secret may no longer work, so read the new one with
another API key.

The kind of the error is `not_found` if there is no such key.
""".
-spec rotate_secret(permitio:client(), ApiKeyId :: binary()) ->
    {ok, permitio_models:api_key_read()} | {error, permitio:error()}.
rotate_secret(Client, ApiKeyId) ->
    permitio_call:run(Client, #{
        operation => ~"rotate_api_key",
        method => post,
        path => ~"/v2/api-key/{api_key_id}/rotate-secret",
        resend => never,
        args => #{api_key_id => ApiKeyId},
        reply => {model, api_key_read}
    }).
