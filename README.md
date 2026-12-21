# Permit.io Erlang client

Use this Erlang/OTP client to manage users, tenants, roles and resources through the
[Permit.io API][api]. The `openapi` application provides one module per API group. Each
operation builds an HTTP request and returns an Erlang result tuple.

[Getting started](#getting-started) · [API modules](#api-modules) ·
[Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [Apache 2.0](LICENSE)

## Getting started

The client builds from source with rebar3. CI uses Erlang/OTP 29.2 and rebar3 3.28.1.

```sh
git clone https://github.com/permitio/permit-erlang.git
cd permit-erlang
rebar3 compile
rebar3 eunit
```

The tests use synthetic data and require no Permit account. To try the client interactively,
run `rebar3 shell` in the checkout. To embed the client in an OTP application, add `openapi`
as a Git dependency in `rebar.config` and include it in the application's `applications` list.
Pin a reviewed revision by replacing `COMMIT_SHA` with the output of `git rev-parse HEAD`
from your checkout.

```erlang
{deps, [
    {openapi, {git, "https://github.com/permitio/permit-erlang.git", {ref, "COMMIT_SHA"}}}
]}.
```

## List users

This read-only example requests the first page of users and returns only the total count.
Before starting the shell, set `PERMIT_PROJECT_ID` and `PERMIT_ENVIRONMENT_ID` to the project
and environment IDs or keys. Inject `PERMIT_API_KEY` as a secret with permission to read users.
Keep it in a trusted backend process.

Paste the whole expression into `rebar3 shell`. A single expression keeps the key and full
response out of the shell's normal output.

```erlang
(fun() ->
    Read = fun(Name) ->
        case os:getenv(Name) of
            false -> error({missing_setting, Name});
            "" -> error({empty_setting, Name});
            Value -> unicode:characters_to_binary(Value)
        end
    end,
    Config = #{
        host => <<"https://api.permit.io">>,
        auth => #{'HTTPBearer' => Read("PERMIT_API_KEY")},
        api_key_prefix => #{<<"Authorization">> => <<"Bearer">>}
    },
    Options = #{cfg => Config, params => #{page => 1, per_page => 10}},
    Result = openapi_users_api:list_users(
        ctx:background(),
        Read("PERMIT_PROJECT_ID"),
        Read("PERMIT_ENVIRONMENT_ID"),
        Options
    ),
    case Result of
        {ok, #{<<"total_count">> := Count}, _} -> {ok, Count};
        {ok, _, _} -> {error, unexpected_response};
        {error, invalid_json, _} -> {error, invalid_json};
        {error, _, #{status := Status}} -> {error, {http, Status}};
        {error, _} -> {error, request_failed}
    end
end)().
```

A response with 42 users produces `{ok, 42}`. The count covers all matching users, even when
the page contains only ten. The endpoint path already includes `/v2`. Keep `host` fixed to
a trusted HTTPS origin and supply the raw key once, without the `Bearer` prefix.

## Configure requests

- Pass `cfg` to configure a single call. When `cfg` is absent, the client reads the
  `config` environment setting of the `openapi` application. The default host is
  `https://api.permit.io`.
- Use binary IDs and keys. The client escapes each path segment. Supply the original
  values, including any spaces or slashes. Empty segments, `.` and `..` return
  `{error, invalid_path_segment}`.
- Use `params` for the operation's supported query parameters. For `list_users/4`,
  these are `search`, `page` and `per_page`.

## API modules

Each operation offers a short form and a form accepting an extra options map. Use the
longer form for per-request authentication and query parameters. The links below open
the source definitions, including the parameter order and request paths.

| Task | Module | Function with options |
| --- | --- | --- |
| List projects | [Projects](src/openapi_projects_api.erl) | `list_projects/2` |
| Fetch a user | [Users](src/openapi_users_api.erl) | `get_user/5` |
| List tenants | [Tenants](src/openapi_tenants_api.erl) | `list_tenants/4` |
| Inspect a role | [Roles](src/openapi_roles_api.erl) | `get_role/5` |
| Role grants | [Assignments](src/openapi_role_assignments_api.erl) | `list_role_assignments/4` |
| Inspect a resource | [Resources](src/openapi_resources_api.erl) | `get_resource/5` |

Browse all [client modules](src/) and the [live API reference][api]. This client is based
on an OpenAPI snapshot. Check the current API documentation before using a newly added endpoint.

## Handle failures

For a synchronous HTTP response, match `{ok, Body, Info}` or `{error, Body, Info}`.
The `Info` map contains the HTTP status and headers. Check the API key and its scope
for a 401 or 403 response. A malformed JSON response returns `{error, invalid_json, Info}`.
Transport failures return `{error, Reason}`. Check the outcome of a write before retrying
it. Avoid logging request options, headers or raw response bodies.

**Updating an existing integration?** JSON object keys are now binaries. For example,
match `#{<<"data">> := Users}` when reading a page. This avoids creating permanent Erlang
atoms from remote input. Move any shared client settings to the `openapi` application,
or pass `cfg` explicitly on each request.

Report reproducible bugs through [GitHub issues][issues] and security concerns
[privately](SECURITY.md). Contributors follow the [code of conduct](CODE_OF_CONDUCT.md).

[api]: https://api.permit.io/v2/redoc
[issues]: https://github.com/permitio/permit-erlang/issues
