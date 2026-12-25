-module(permitio_condition_set_rules).
-moduledoc """
The condition set rules of an environment. A rule gives the users of a user set a permission on the
resources of a resource set.

```erlang
{ok, _} = permitio_condition_set_rules:create(my_permit, #{
    user_set => ~"adults", permission => ~"document:read", resource_set => ~"public_documents"
}).
```

To create the sets, use `m:permitio_condition_sets`.

These calls always go to the Permit API, also if the option `facts_via_pdp` of the client is set.
""".

-export([list/1, list/2, all/1, all/2, create/2, delete/2]).
-export_type([list_options/0]).

-doc """
The options of `list/2` and `all/2`. All can be left out.

- `user_set`: only the rules of this user set, as its key.
- `permission`: only the rules that give the permission to perform this action, as the key of the
  action alone, such as `~"read"`. The API finds no rule for an action that is given with its
  resource, such as `~"document:read"`.
- `resource_set`: only the rules for this resource set, as its key.
- `page`: the number of the page, from 1. `all/2` starts there. Default: 1.
- `per_page`: how many rules a page has, at most 100. Default: 30, and 100 for `all/2`.
""".
-type list_options() :: #{
    user_set => binary(),
    permission => binary(),
    resource_set => binary(),
    page => pos_integer(),
    per_page => pos_integer()
}.

-define(FILTERS, [
    {user_set, text},
    {permission, text},
    {resource_set, text}
]).

-doc "Returns the first page of the rules, as `list/2` does.".
-spec list(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:condition_set_rule_read())}
    | {error, permitio:error()}.
list(Client) ->
    list(Client, #{}).

-doc "Returns one page of the rules that the options select.".
-spec list(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:condition_set_rule_read())}
    | {error, permitio:error()}.
list(Client, Options) ->
    permitio_call:page(Client, list_request(Options)).

-doc "Returns an iterator over all rules. Read it with `m:permitio_pages`.".
-spec all(permitio:client()) -> permitio_pages:iterator(permitio_models:condition_set_rule_read()).
all(Client) ->
    all(Client, #{}).

-doc """
Returns an iterator over all rules that the options select. Read it with `m:permitio_pages`.

A wrong option is an error of the first page.
""".
-spec all(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:condition_set_rule_read()).
all(Client, Options) ->
    permitio_call:all(Client, list_request(Options)).

list_request(Options) ->
    #{
        operation => ~"list_set_permissions",
        method => get,
        path => ~"/v2/facts/{proj_id}/{env_id}/set_rules",
        options => {?FILTERS, Options},
        reply => {model, condition_set_rule_read}
    }.

-doc """
Creates a rule. Returns the rules that the API created.

After an error of the kind `connection`, `timeout` or `server`, the rule may exist, and `list/2`
tells.

The kind of the error is:

- `conflict` if there is already such a rule.
- `not_found` if there is no such user set, resource set or action.
""".
-spec create(permitio:client(), permitio_models:condition_set_rule_create()) ->
    {ok, [permitio_models:condition_set_rule_read()]} | {error, permitio:error()}.
create(Client, Rule) ->
    permitio_call:run(Client, #{
        operation => ~"assign_set_permissions",
        method => post,
        path => ~"/v2/facts/{proj_id}/{env_id}/set_rules",
        body => {{model, condition_set_rule_create}, ~"rule", Rule},
        reply => {list, {model, condition_set_rule_read}}
    }).

-doc """
Deletes a rule.

The kind of the error is `not_found` if there is no such rule. An earlier attempt of the same call
may have deleted it, so `not_found` can mean that too.
""".
-spec delete(permitio:client(), permitio_models:condition_set_rule_remove()) ->
    ok | {error, permitio:error()}.
delete(Client, Rule) ->
    permitio_call:run(Client, #{
        operation => ~"unassign_set_permissions",
        method => delete,
        path => ~"/v2/facts/{proj_id}/{env_id}/set_rules",
        body => {{model, condition_set_rule_remove}, ~"rule", Rule}
    }).
