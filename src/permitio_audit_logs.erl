-module(permitio_audit_logs).
-moduledoc """
The audit logs of an environment, which record the decisions of its PDPs.

```erlang
{ok, #{items := Denied}} = permitio_audit_logs:list(my_permit, #{
    users => [~"alice"], decision => false, timestamp_from => ~"2026-01-01T00:00:00Z"
}).
```

A decision appears here some time after the PDP made it.

An audit log has what the application sent to the PDP, such as the attributes of a user. No print or
log shows these values, nor the email and the name of the user. Call such a value to read it, or
open all of them with `permitio:reveal/1`. Keys are shown.
""".

-export([list/1, list/2, all/1, all/2, get/2]).
-export_type([list_options/0]).

-doc """
The options of `list/2` and `all/2`. All can be left out.

- `action`: only decisions about the action with this key. Use it only for a key without capital
  letters and hyphens. For another key, such as `createUser` or `read-all`, the API can return an
  empty list although there are decisions. List those without this option, and compare the `action`
  of each audit log. Compare it also if you need exactly one action: `~"read"` can find `Read` and
  `read-all` too.
- `decision`: only decisions with this result: `true` for allowed, `false` for denied.
- `pdp_id`: only the decisions of one PDP, by the ID of its configuration.
- `query`: only the answers to one kind of query: `~"check"`, which includes bulk checks,
  `~"get_user_permissions"` or `~"get_authorized_users"`, or `~"none"` for every kind. Default:
  `~"check"`.
- `resources`: only decisions about these types of resources, as the key of one type or a list of
  keys. The API cannot list the decisions about one resource instance.
- `tenant`: only decisions in the tenant with this key.
- `timestamp_from`: only decisions from this time on, as a text such as `~"2026-01-02T03:04:05Z"` or
  as seconds since 1970. The API takes whole seconds, so a time within a second is moved back to its
  start.
- `timestamp_to`: only decisions up to this time, in the same form. A time within a second is moved
  on to its end. One of the two times is enough.
- `users`: only decisions about these users, as one text or a list. Each text is the key, the email
  or the name of a user, in full. The API searches for the text, so it can also find other users:
  `~"ann@acme.com"` finds `joann@acme.com`, and `~"123"` finds `5123`. Compare the `user_key` of
  each audit log if you need exactly these users. For a text of fewer than 3 characters, the API can
  return an empty list although there are decisions.
- `page`: the number of the page, from 1. `all/2` starts there. Default: 1.
- `per_page`: how many audit logs a page has, at most 100. Default: 30, and 100 for `all/2`.
""".
-type list_options() :: #{
    action => binary(),
    decision => boolean(),
    pdp_id => binary(),
    query => permitio_models:audit_log_query_type(),
    resources => binary() | [binary()],
    tenant => binary(),
    timestamp_from => binary() | integer(),
    timestamp_to => binary() | integer(),
    users => binary() | [binary()],
    page => pos_integer(),
    per_page => pos_integer()
}.

-define(FILTERS, [
    {action, text},
    {decision, boolean},
    {pdp_id, text},
    {query, text},
    {resources, texts},
    {tenant, text},
    {timestamp_from, time_from},
    {timestamp_to, time_to},
    {users, texts}
]).

%% The end of the year 9999.
-define(LAST_SECOND, 253402300799).

-doc """
Returns the first page of the audit logs of checks, with the newest first, as `list/2` does.
""".
-spec list(permitio:client()) ->
    {ok, permitio_pages:page(permitio_models:audit_log_read())} | {error, permitio:error()}.
list(Client) ->
    list(Client, #{}).

-doc """
Returns one page of the audit logs that the options select, with the newest first.

The API gives only the first 10,000 audit logs of a list. A page that would end after them is an
error of the kind `api` with the status 400, also if the page starts before. Use the options to read
others, such as `timestamp_from` and `timestamp_to`.
""".
-spec list(permitio:client(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:audit_log_read())} | {error, permitio:error()}.
list(Client, Options) ->
    permitio_call:page(Client, list_request(Options)).

-doc """
Returns an iterator over the audit logs of all checks, with the newest first, as `all/2` does. Read
it with `m:permitio_pages`.
""".
-spec all(permitio:client()) -> permitio_pages:iterator(permitio_models:audit_log_read()).
all(Client) ->
    all(Client, #{}).

-doc """
Returns an iterator over all audit logs that the options select, with the newest first. Read it with
`m:permitio_pages`.

With the default size of a page, it reads up to 9,900 audit logs to the end. If there are more, it
reads on until `list/2` cannot reach the next page, and then gives an error of the kind `api` with
the status 400. That can be after the last audit log, because only an empty page ends the list. With
a `per_page` that does not divide 10,000, the last audit logs before the limit can be missing.

Use `timestamp_from` and `timestamp_to` to read a shorter time. To keep the audit logs that came
before an error, read them with `permitio_pages:next/1`. A wrong option is an error of the first
page.
""".
-spec all(permitio:client(), list_options()) ->
    permitio_pages:iterator(permitio_models:audit_log_read()).
all(Client, Options) ->
    permitio_call:all(Client, list_request(Options)).

list_request(Options) ->
    #{
        operation => ~"list_audit_logs",
        method => get,
        path => ~"/v2/pdps/{proj_id}/{env_id}/audit_logs",
        options => {?FILTERS, both_times(Options)},
        check => fun(_) -> in_order(Options) end,
        reply => {model, audit_log_read}
    }.

%% The API filters by time only if it gets both ends, and neither is 0.
both_times(#{timestamp_from := _, timestamp_to := _} = Options) ->
    Options;
both_times(#{timestamp_from := _} = Options) ->
    Options#{timestamp_to => ?LAST_SECOND};
both_times(#{timestamp_to := _} = Options) ->
    Options#{timestamp_from => 1};
both_times(Options) ->
    Options.

%% The table refuses what is no time. `null` has a better message there.
in_order(#{timestamp_from := From, timestamp_to := To}) when
    is_binary(From) orelse is_integer(From), is_binary(To) orelse is_integer(To)
->
    permitio_options:nanoseconds(From, ~"timestamp_from") =<
        permitio_options:nanoseconds(To, ~"timestamp_to") orelse
        permitio_codec:refuse(~"timestamp_to", ~"is before timestamp_from");
in_order(_) ->
    ok.

-doc """
Returns an audit log by its ID, with the decision log of the policy engine in `raw_data`.

The kind of the error is `not_found` if there is no such audit log. For a short time, that can also
be so for an audit log that `list/2` has returned. Then try again.
""".
-spec get(permitio:client(), AuditLogId :: binary()) ->
    {ok, permitio_models:audit_log_detailed_read()} | {error, permitio:error()}.
get(Client, AuditLogId) ->
    permitio_call:run(Client, #{
        operation => ~"get_detailed_audit_log",
        method => get,
        path => ~"/v2/pdps/{proj_id}/{env_id}/audit_logs/{log_id}",
        args => #{log_id => AuditLogId},
        reply => {model, audit_log_detailed_read}
    }).
