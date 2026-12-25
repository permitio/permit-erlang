---
name: permit-erlang-migrate
description: Upgrade an Erlang or Elixir application to the Permit SDK 1.0 (the package permitio), from the earlier client with the application name openapi or from raw HTTP calls to Permit.
---

# Upgrade a Permit Erlang application

Read the [migration guide][guide]. Apply the entries that concern the application, and report the
results with their IDs.

## Every upgrade

1. Find where `rebar.config` and `rebar.lock`, or `mix.exs` and `mix.lock`, name the SDK, and run
   the application's tests before you change anything. Do not downgrade.
2. Change the code as described below.
3. Run the tests with fake replies. Review the changes of the lock file. Never use live Permit
   credentials or write to a real environment.
4. Report each ID that you applied, each place that needs a decision of the owner, and what you did
   not test.

## To 1.0

1. Check that the application runs on Erlang/OTP 27.3.4 or later.
2. Find every call to Permit: search the code, the tests and the configuration for `openapi`,
   `permit-erlang`, `api.permit.io`, `cloudpdp`, `7766` and `/allowed`. An application can list the
   client and still send its own HTTP requests. The application `openapi` can also be a generated
   client of another service: that one stays.
3. Still on the old code, make sure that a test covers each of these calls: what it sends, the
   result, and what happens if the call fails. Add those that are missing. Erlang reports a wrong
   module or function only when the line runs, so a call without a test can hide a mistake.
4. ERL-1-02, ERL-1-04 and ERL-1-08 concern every application. Look at the clauses that take every
   result, at the time limits, and at the environment variables where the application runs.
5. Before you change the code, search for the changes that the compiler does not report:

   | Search for | Entry |
   | --- | --- |
   | `openapi_`, also in tests, in `sys.config`, in `apply(` and in calls with a module in a variable | ERL-1-01 |
   | `{ok, _, _}`, `{error, _, _}` and other clauses with three elements, and `_ ->` after them | ERL-1-02 |
   | `invalid_path_segment`, `invalid_json` and `status :=` | ERL-1-02 |
   | `encode(` and `params =>` with a name that is not in the type of the request, or with a value that can be missing | ERL-1-03 |
   | `recv_timeout`, `connect_timeout`, `timer:sleep(` and functions that call themselves again after an error | ERL-1-04 |
   | `gen_server:call(` to a process that calls Permit | ERL-1-04 |
   | `<<"` as a name in a match, in `maps:get(`, `maps:find(` and `is_map_key(` on a reply | ERL-1-05 |
   | `<<"extends">>`, `<<"env_id">>`, `<<"org_id">>`, `<<"reason">>` and `<<"client_secret">>` | ERL-1-05 |
   | `<<"email">>`, `<<"first_name">>`, `<<"last_name">>`, `<<"attributes">>` and `<<"secret">>` | ERL-1-06 |
   | `jsx:encode(`, `json:encode(`, `term_to_binary(`, `ets:insert(` and `=:=` with a reply or a part of one | ERL-1-06 |
   | `null`, `undefined` and, in Elixir, `nil` in a request, most of all in one for an update | ERL-1-07 |
   | `PERMIT_API_KEY`, `PERMIT_API_URL`, `PERMIT_PDP_URL` and `set_env(openapi` | ERL-1-08 |
   | `<<"data">>`, `<<"total_count">>`, and `length(`, `[]` or a list comprehension on the result of a function whose name starts with `list_` | ERL-1-09 |
   | `404` after a delete or an unassign, and jobs that try a removal again | ERL-1-10 |
   | `proxy`, `HTTPS_PROXY`, `https_proxy` and `follow_redirect` | ERL-1-11 |
   | Strings, such as `"alice"`, and `list_to_binary(` in a request or in attributes, texts with letters such as `ë`, and keys that can be blank or have a slash | ERL-1-12 |

6. Add the new dependency with ERL-1-20, and then change the calls, one module at a time:
   - the client and its settings: ERL-1-21 and ERL-1-22
   - the names of the functions: ERL-1-23. Take the project and the environment out of each call when
     you change its name. ERL-1-24 lists the functions that have them in another place.
   - the maps of the requests: ERL-1-25
   - functions that 1.0 does not have: ERL-1-27. Ask the owner before you remove what they did.
   - requests with an HTTP library: ERL-1-26
7. Take out the old dependency, and run `rebar3 xref` with the checks of ERL-1-01, or
   `mix compile --force --warnings-as-errors`. Run Dialyzer if the project has it. It finds clauses
   that can't match and wrong fields.
8. Test a user who is allowed, a user who is denied, and a PDP that cannot be reached. The last one
   must not give access. Start the client of the tests with `max_retries => 0`, so that they do not
   wait for repeats. If the application only manages users, roles or other data, test each call with
   a failure instead.
9. Search again for `openapi`. Take `hackney`, `jsx` and `ctx` out of the dependencies only if
   nothing else in the application uses them.

[guide]: https://github.com/permitio/permit-erlang/blob/main/MIGRATION.md
