-module(permitio_elements_configs).
-moduledoc """
The configurations of Permit Elements, the interfaces of Permit that you embed in your application.

Early access: the API can change, and these functions with it, also in a minor release.

```erlang
{ok, _} = permitio_elements_configs:create(my_permit, #{
    key => ~"members",
    name => ~"Members",
    elements_type => ~"user_management",
    settings => #{},
    roles_to_levels => #{'LEVEL_1' => [~"admin"]}
}).
```

A function for one configuration takes its key or its ID.

No print or log shows the settings of a configuration in a reply, nor the URL of its webhook. Call
such a value to read it, or open all of them with `permitio:reveal/1`. A reply does not have the
bearer token of the webhook.
""".

-export([list/1, list/2, all/1, all/2, get/2, create/2, update/3, delete/2]).
-export_type([list_options/0]).

-doc """
The options of `list/2` and `all/2`. All can be left out.

- `page`: the number of the page, from 1. `all/2` starts there. Default: 1.
- `per_page`: how many configurations a page has, at most 100. Default: 30, and 100 for `all/2`.
""".
-type list_options() :: #{
    page => pos_integer(),
    per_page => pos_integer()
}.

-doc """
Returns the first page of the configurations, as `list/2` does.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec list(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:elements_config_read())} | {error, permitio:error()}.
list(Client) ->
    list(Client, #{}).

-doc """
Returns one page of the configurations.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec list(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:elements_config_read())} | {error, permitio:error()}.
list(Client, Options) ->
    permitio_call:page(Client, list_request(Options)).

-doc """
Returns an iterator over all configurations. Read it with `m:permitio_pages`.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec all(permitio:client()) -> permitio_pages:iterator(permitio_models:elements_config_read()).
all(Client) ->
    all(Client, #{}).

-doc """
Returns an iterator over the configurations, from the page of the options on. Read it with
`m:permitio_pages`.

A wrong option is an error of the first page.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec all(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:elements_config_read()).
all(Client, Options) ->
    permitio_call:all(Client, list_request(Options)).

list_request(Options) ->
    #{
        operation => ~"list_elements_configs",
        method => get,
        path => ~"/v2/elements/{proj_id}/{env_id}/config",
        options => {[], Options},
        reply => {model, elements_config_read}
    }.

-doc """
Returns a configuration. The kind of the error is `not_found` if there is no such configuration.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec get(permitio:client(), Config :: binary()) ->
    {ok, permitio_models:elements_config_read()} | {error, permitio:error()}.
get(Client, Config) ->
    permitio_call:run(Client, #{
        operation => ~"get_elements_config",
        method => get,
        path => ~"/v2/elements/{proj_id}/{env_id}/config/{elements_config_id}",
        args => #{elements_config_id => Config},
        reply => {model, elements_config_read}
    }).

-doc """
Creates a configuration.

It returns the configuration that was created. Its `roles_to_levels` leaves out the roles of the new
configuration. `get/2` returns them.

The kind of the error is `conflict` if the key is taken.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec create(permitio:client(), permitio_models:elements_config_create()) ->
    {ok, permitio_models:elements_config_read()} | {error, permitio:error()}.
create(Client, Config) ->
    permitio_call:run(Client, #{
        operation => ~"create_elements_config",
        method => post,
        path => ~"/v2/elements/{proj_id}/{env_id}/config",
        body => {{model, elements_config_create}, ~"config", Config},
        secrets => fun secrets/1,
        reply => {model, elements_config_read}
    }).

-doc """
Changes a configuration.

The map needs `roles_to_levels`. A role that it leaves out keeps its level. To take the level of a
role away, list the role under `HIDDEN`. A `webhook` replaces both the URL and the bearer token of
the old one, so a webhook without a token removes the token.

It returns the configuration after the change. Its `roles_to_levels` leaves out the roles that had
no level before. `get/2` returns them.

The kind of the error is `not_found` if there is no such configuration.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec update(permitio:client(), Config :: binary(), permitio_models:elements_config_update()) ->
    {ok, permitio_models:elements_config_read()} | {error, permitio:error()}.
update(Client, Config, Update) ->
    permitio_call:run(Client, #{
        operation => ~"update_elements_config",
        method => patch,
        path => ~"/v2/elements/{proj_id}/{env_id}/config/{elements_config_id}",
        args => #{elements_config_id => Config},
        body => {{model, elements_config_update}, ~"update", Update},
        secrets => fun secrets/1,
        reply => {model, elements_config_read}
    }).

%% The URL of a webhook can hold a credential too.
secrets(#{~"webhook" := Webhook}) -> maps:values(Webhook);
secrets(_) -> [].

-doc """
Deletes a configuration.

The kind of the error is `not_found` if there is no such configuration. If the call was sent again
after a failure, a configuration that is gone by then counts as deleted.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec delete(permitio:client(), Config :: binary()) -> ok | {error, permitio:error()}.
delete(Client, Config) ->
    permitio_call:run(Client, #{
        operation => ~"delete_elements_config",
        method => delete,
        %% This path has no `config`, unlike the others.
        path => ~"/v2/elements/{proj_id}/{env_id}/{elements_config_id}",
        args => #{elements_config_id => Config}
    }).
