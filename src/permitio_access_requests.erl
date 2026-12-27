-module(permitio_access_requests).
-moduledoc """
The access requests of Permit Elements, for users who are not logged in there.

Early access: the API can change, and these functions with it, also in a minor release.

```erlang
Alice = #{config => ~"document-access", user => ~"alice", tenant => ~"acme"},
{ok, #{id := Id}} = permitio_access_requests:create(my_permit, Alice, #{
    details => #{role => ~"editor", tenant => ~"acme"}, reason => ~"I write the minutes"
}),
{ok, _} = permitio_access_requests:approve(my_permit, Alice#{user := ~"dana"}, Id, #{}).
```

The client uses its API key, and each function acts as the user in its second argument: the one who
asks in `create/3` and `cancel/3`, and the reviewer in `approve/4` and `deny/4`. For a user who is
logged in, `m:permitio_elements` does the same with the token of the login.

An access request is named by its ID.

No print or log shows the email and the names of users in a list. Call such a value to read it, or
open all of them with `permitio:reveal/1`.
""".

-export([list/2, list/3, all/2, all/3, get/3, create/3, update_reviewer/4]).
-export([approve/4, deny/4, cancel/3]).
-export_type([actor/0, list_options/0]).

-doc """
The user that a call acts as. Each value is a key or an ID.

- `config`: the Elements configuration that the requests belong to, see
  `m:permitio_elements_configs`.
- `user`: the user who asks, or the reviewer.
- `tenant`: the tenant in which the user acts.
""".
-type actor() :: #{config := binary(), user := binary(), tenant := binary()}.

-doc """
The options of `list/3` and `all/3`. All can be left out.

- `resource`: only the requests for this resource, as its key or ID.
- `resource_instance_id`: only the requests for this resource instance, as its key without the
  resource, such as `~"doc-1"`, or its ID. A configuration for the instances of a resource needs it:
  without it, the API answers with the status 400. For a configuration for tenants, the API ignores
  it.
- `role`: only the requests for this role, as its key or ID.
- `status`: only the requests with this status, such as `~"pending"`.
- `page`: the number of the page, from 1. `all/3` starts there. Default: 1.
- `per_page`: how many requests a page has, at most 100. Default: 30, and 100 for `all/3`.
""".
-type list_options() :: #{
    resource => binary(),
    resource_instance_id => binary(),
    role => binary(),
    status => permitio_models:request_status(),
    page => pos_integer(),
    per_page => pos_integer()
}.

-define(FILTERS, [
    {resource, text},
    {resource_instance_id, text},
    {role, text},
    {status, text}
]).

-doc """
Returns the first page of the access requests that the user can see, as `list/3` does.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec list(permitio:client(), actor()) ->
    {ok, permitio_pages:page(permitio_models:access_request_list_item())}
    | {error, permitio:error()}.
list(Client, Actor) ->
    list(Client, Actor, #{}).

-doc """
Returns one page of the access requests that the user can see and that the options select.

A user with level 1 or 2 in the configuration sees the requests of other users too. A user with
level 3 sees only their own.

The kind of the error is `unauthorized` if there is no such user or tenant, or if the user is not in
the tenant.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec list(permitio:client(), actor(), list_options()) ->
    {ok, permitio_pages:page(permitio_models:access_request_list_item())}
    | {error, permitio:error()}.
list(Client, Actor, Options) ->
    permitio_call:page(Client, list_request(Actor, Options)).

-doc """
Returns an iterator over all access requests that the user can see. Read it with `m:permitio_pages`.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec all(permitio:client(), actor()) ->
    permitio_pages:iterator(permitio_models:access_request_list_item()).
all(Client, Actor) ->
    all(Client, Actor, #{}).

-doc """
Returns an iterator over all access requests that the user can see and that the options select. Read
it with `m:permitio_pages`.

A wrong option is an error of the first page. `list/3` says which requests a user can see, and names
the kinds of errors.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec all(permitio:client(), actor(), list_options()) ->
    permitio_pages:iterator(permitio_models:access_request_list_item()).
all(Client, Actor, Options) ->
    permitio_call:all(Client, list_request(Actor, Options)).

list_request(Actor, Options) ->
    #{
        operation => ~"list_access_requests",
        method => get,
        path =>
            <<"/v2/facts/{proj_id}/{env_id}/access_requests/{elements_config_id}/user/{user_id}",
                "/tenant/{tenant_id}">>,
        args => args(Actor),
        options => {?FILTERS, Options},
        check => fun(_) -> check_actor(Actor) end,
        reply => {model, access_request_list_item}
    }.

-doc """
Returns an access request.

The API refuses this for a user who may not review the request, also for the one who made it.
`list/3` returns the requests of that user.

The kind of the error is `unauthorized` if there is no such user or tenant, or if the user is not in
the tenant.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec get(permitio:client(), actor(), Request :: binary()) ->
    {ok, permitio_models:access_request_read()} | {error, permitio:error()}.
get(Client, Actor, Request) ->
    permitio_call:run(Client, #{
        operation => ~"get_access_request",
        method => get,
        path =>
            <<"/v2/facts/{proj_id}/{env_id}/access_requests/{elements_config_id}/user/{user_id}",
                "/tenant/{tenant_id}/{access_request_id}">>,
        args => args(Actor, Request),
        check => fun(_) -> check_actor(Actor) end,
        reply => {model, access_request_read}
    }).

-doc """
Creates an access request for the user, and returns it.

The kind of the error is `unauthorized` if there is no such user or tenant, or if the user is not in
the tenant.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec create(permitio:client(), actor(), permitio_models:access_request_user_create()) ->
    {ok, permitio_models:access_request_read()} | {error, permitio:error()}.
create(Client, Actor, Request) ->
    permitio_call:run(Client, #{
        operation => ~"create_access_request",
        method => post,
        path =>
            <<"/v2/facts/{proj_id}/{env_id}/access_requests/{elements_config_id}/user/{user_id}",
                "/tenant/{tenant_id}">>,
        args => args(Actor),
        body => {{model, access_request_user_create}, ~"request", Request},
        check => fun(_) -> check_actor(Actor) end,
        reply => {model, access_request_read}
    }).

-doc """
Changes the review of an access request, and returns the request after the change.

The API has refused this call for every caller so far, so expect an error of the kind `forbidden`.
`permitio_elements:update_access_request_reviewer/5` does the same for a user who is logged in. The
kind of the error is `unauthorized` if there is no such user or tenant, or if the user is not in the
tenant.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec update_reviewer(
    permitio:client(), actor(), Request :: binary(), permitio_models:access_request_review()
) ->
    {ok, permitio_models:access_request_read()} | {error, permitio:error()}.
update_reviewer(Client, Actor, Request, Review) ->
    permitio_call:run(Client, #{
        operation => ~"update_access_request_reviewer",
        method => patch,
        path =>
            <<"/v2/facts/{proj_id}/{env_id}/access_requests/{elements_config_id}/user/{user_id}",
                "/tenant/{tenant_id}/{access_request_id}/reviewer">>,
        args => args(Actor, Request),
        body => {{model, access_request_review}, ~"review", Review},
        check => fun(_) -> check_actor(Actor) end,
        reply => {model, access_request_read}
    }).

-doc """
Approves an access request as a reviewer, and returns it after the change.

This gives the user who made it the role that they asked for, in the tenant or on the resource
instance of the request. To give another role, first change the request with
`permitio_elements:update_access_request_reviewer/5`. A review with a `role` is refused here.

A reviewer is a user with level 1 in the configuration, or with level 2 if the role of the request
is not itself at level 1.

The kind of the error is:

- `forbidden` if the user may not do this, also for their own request, or if the request is not
  pending.
- `unauthorized` if there is no such user or tenant, or if the user is not in the tenant.

After an error of the kind `connection`, `timeout` or `server`, the API may have approved it. The
client does not send the call again, so read the status first.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec approve(
    permitio:client(), actor(), Request :: binary(), permitio_models:access_request_review()
) ->
    {ok, permitio_models:access_request_read()} | {error, permitio:error()}.
approve(Client, Actor, Request, Review) ->
    permitio_call:run(Client, #{
        operation => ~"approve_access_request",
        method => put,
        path =>
            <<"/v2/facts/{proj_id}/{env_id}/access_requests/{elements_config_id}/user/{user_id}",
                "/tenant/{tenant_id}/{access_request_id}/approve">>,
        %% The API refuses a request that is not pending any more.
        resend => if_refused,
        args => args(Actor, Request),
        body => {{model, access_request_review}, ~"review", Review},
        check => fun(Json) ->
            check_no_role(Json),
            check_actor(Actor)
        end,
        reply => {model, access_request_read}
    }).

check_no_role(#{~"role" := _}) ->
    permitio_codec:refuse(
        ~"review.role",
        <<"is ignored by the API here. Set it with ",
            "permitio_elements:update_access_request_reviewer/5 first">>
    );
check_no_role(_) ->
    ok.

-doc """
Denies an access request as a reviewer, and returns it after the change. The users who can approve
it can also deny it.

The kind of the error is:

- `forbidden` if the user may not do this, or if the request is not pending.
- `unauthorized` if there is no such user or tenant, or if the user is not in the tenant.

After an error of the kind `connection`, `timeout` or `server`, the API may have denied it. The
client does not send the call again, so read the status first.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec deny(
    permitio:client(), actor(), Request :: binary(), permitio_models:access_request_review_deny()
) ->
    {ok, permitio_models:access_request_read()} | {error, permitio:error()}.
deny(Client, Actor, Request, Review) ->
    permitio_call:run(Client, #{
        operation => ~"deny_access_request",
        method => put,
        path =>
            <<"/v2/facts/{proj_id}/{env_id}/access_requests/{elements_config_id}/user/{user_id}",
                "/tenant/{tenant_id}/{access_request_id}/deny">>,
        resend => if_refused,
        args => args(Actor, Request),
        body => {{model, access_request_review_deny}, ~"review", Review},
        check => fun(_) -> check_actor(Actor) end,
        reply => {model, access_request_read}
    }).

-doc """
Cancels an access request, and returns it after the change. Only the user who made it can do this.

The API also refuses a user who may not manage users in the Elements configuration. For such a user,
use `permitio_elements:cancel_access_request/4`.

The kind of the error is:

- `forbidden` if the user may not do this, or if the request is not pending.
- `unauthorized` if there is no such user or tenant, or if the user is not in the tenant.

After an error of the kind `connection`, `timeout` or `server`, the API may have canceled it. The
client does not send the call again, so read the status first.

Early access: the API can change, and this function with it, also in a minor release.
""".
-spec cancel(permitio:client(), actor(), Request :: binary()) ->
    {ok, permitio_models:access_request_read()} | {error, permitio:error()}.
cancel(Client, Actor, Request) ->
    permitio_call:run(Client, #{
        operation => ~"cancel_access_request",
        method => put,
        path =>
            <<"/v2/facts/{proj_id}/{env_id}/access_requests/{elements_config_id}/user/{user_id}",
                "/tenant/{tenant_id}/{access_request_id}/cancel">>,
        resend => if_refused,
        args => args(Actor, Request),
        check => fun(_) -> check_actor(Actor) end,
        reply => {model, access_request_read}
    }).

args(Actor, Request) ->
    (args(Actor))#{access_request_id => Request}.

%% What is missing is refused as a blank text, and `check_actor/1` refuses what is no map.
args(#{} = Actor) ->
    #{
        elements_config_id => maps:get(config, Actor, ~""),
        user_id => maps:get(user, Actor, ~""),
        tenant_id => maps:get(tenant, Actor, ~"")
    };
args(_) ->
    #{}.

check_actor(Actor) ->
    permitio_codec:known([config, user, tenant], Actor, ~"the second argument").
