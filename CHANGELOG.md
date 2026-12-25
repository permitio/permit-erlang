# Changelog

From 1.0.0 on, the text of a version is also the text of its [GitHub release][releases].

## 1.0.0

The first published version, with a new client and a new public API. It replaces the client that was
in this repository before. If your application has that one as a Git dependency, move to the Hex
package `permitio`. The [migration guide](https://github.com/permitio/permit-erlang/blob/main/MIGRATION.md)
describes each change that it has to make.

- The package needs Erlang/OTP 27.3.4 or later, and is tested on OTP 27, 28 and 29. It has no
  dependencies, and it works from Elixir too.
- `permitio:start_link/1` starts a client, and `permitio:child_spec/1` puts it under a supervisor. It
  reads the API key and the addresses from `PERMIT_API_KEY`, `PERMIT_PDP_URL` and `PERMIT_API_URL` if
  you do not pass them. All processes of an application can share one client. `with_scope`,
  `with_timeout` and `wait_for_sync` return views of it on the same connections.
- `permitio` has the decisions: `check`, `bulk_check`, `filter_objects`, `check_in_all_tenants`,
  `check_url`, `get_user_tenants`, `get_user_permissions` and `get_authorized_users`.
  `get_local_role_assignments` and `get_all_local_role_assignments` list the role assignments that
  the PDP holds. `permitio_authzen` has the evaluations, searches and metadata of AuthZEN. See
  [Decisions](https://github.com/permitio/permit-erlang/blob/main/docs/decisions.md).
- 27 more modules manage users, tenants, roles, resources, relationships, condition sets, projects,
  environments and the other parts of the Permit API. Each one has an
  [example](https://github.com/permitio/permit-erlang/tree/main/examples).
- Requests and replies are maps with atoms as names, and each has a type in `permitio_models`. An
  update tells `null` from a field that you leave out. `list` returns one page, and `permitio_pages`
  reads all pages.
- Every call returns `{ok, Result}`, `ok` or `{error, Error}`. The kind of the error is an atom, such
  as `not_found`. A wrong argument is an error too, such as a blank key, a blank filter or a blank
  tenant of a role, and nothing is sent.
- Each call has one time limit for all its attempts, 30 seconds by default. The SDK sends a request
  again only where that is safe. See [the HTTP
  client](https://github.com/permitio/permit-erlang/blob/main/docs/http-client.md).
- `facts_via_pdp` sends users, tenants, role assignments, resource instances and relationship tuples
  through the PDP container, and `wait_for_sync` asks it to wait until a change reaches it.
- Personal data and secrets in a reply are functions, so no print shows them.
  `permitio:reveal/1` opens them, and a request takes them as they are, also as the user of a check.
  Errors and reports of the `logger` hold no API key.

[releases]: https://github.com/permitio/permit-erlang/releases
