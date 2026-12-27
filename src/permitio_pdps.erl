-module(permitio_pdps).
-moduledoc """
The configurations of the PDPs of an environment.

A refresh tells PDPs to read all their data again now, for example after a change in an external
data source. It needs an API key with write or admin access to the environment.

```erlang
{ok, #{pdp_ids := Ids}} = permitio_pdps:refresh(my_permit, #{reason => ~"The staff list changed"}),
io:format("~b PDPs read their data again~n", [length(Ids)]).
```
""".

-export([list/1, list/2, all/1, all/2, refresh/2, refresh_pdp/3]).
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

-doc "Returns the first page of the PDP configurations, as `list/2` does.".
-spec list(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:pdp_config_read())} | {error, permitio:error()}.
list(Client) ->
    list(Client, #{}).

-doc """
Returns one page of the PDP configurations.

They do not have the API keys of the PDPs. `permitio_api_keys:get_environment_key/3` returns the key
of an environment.
""".
-spec list(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:pdp_config_read())} | {error, permitio:error()}.
list(Client, Options) ->
    permitio_call:page(Client, list_request(Options)).

-doc "Returns an iterator over all PDP configurations. Read it with `m:permitio_pages`.".
-spec all(permitio:client()) -> permitio_pages:iterator(permitio_models:pdp_config_read()).
all(Client) ->
    all(Client, #{}).

-doc """
Returns an iterator over the PDP configurations, from the page of the options on. Read it with
`m:permitio_pages`.

A wrong option is an error of the first page.
""".
-spec all(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:pdp_config_read()).
all(Client, Options) ->
    permitio_call:all(Client, list_request(Options)).

list_request(Options) ->
    #{
        operation => ~"list_pdp_configs",
        method => get,
        path => ~"/v2/pdps/{proj_id}/{env_id}/configs",
        options => {[], Options},
        reply => {model, pdp_config_read}
    }.

-doc """
Tells every PDP of the environment to read its data again. This does not wait until they have done
so.

The map can have a `reason`, which the logs show. The API refuses a `shard_id` here. It returns the
ID of the refresh and the IDs of the PDP configurations that it is for.

The kind of the error is:

- `not_found` if the environment has no PDP configuration.
- `validation` if the map has a `shard_id`, or if the environment has too many PDP configurations to
  refresh at once.
""".
-spec refresh(permitio:client(), permitio_models:pdp_data_refresh_request()) ->
    {ok, permitio_models:pdp_data_refresh_response()} | {error, permitio:error()}.
refresh(Client, Request) ->
    permitio_call:run(Client, #{
        operation => ~"refresh_environment_pdp_data",
        method => post,
        path => ~"/v2/pdps/{proj_id}/{env_id}/configs/refresh",
        %% A second refresh only makes the PDPs read the same data again.
        resend => if_failed,
        body => {{model, pdp_data_refresh_request}, ~"request", Request},
        reply => {model, pdp_data_refresh_response}
    }).

-doc """
Tells the PDP of one configuration to read its data again. This does not wait until it has done so.

`PdpId` is the `id` of the configuration. The map can have a `reason`, which the logs show, and the
`shard_id` of the shard to refresh. Without a shard, all of them read their data again. It returns
the ID of the refresh and the ID of the PDP configuration that it is for.

The kind of the error is `not_found` if there is no such PDP configuration.
""".
-spec refresh_pdp(
    permitio:client(), PdpId :: binary(), permitio_models:pdp_data_refresh_request()
) ->
    {ok, permitio_models:pdp_data_refresh_response()} | {error, permitio:error()}.
refresh_pdp(Client, PdpId, Request) ->
    permitio_call:run(Client, #{
        operation => ~"refresh_pdp_data",
        method => post,
        path => ~"/v2/pdps/{proj_id}/{env_id}/configs/{pdp_id}/refresh",
        resend => if_failed,
        args => #{pdp_id => PdpId},
        body => {{model, pdp_data_refresh_request}, ~"request", Request},
        reply => {model, pdp_data_refresh_response}
    }).
