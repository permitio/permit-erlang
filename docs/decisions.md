# Decisions

How the client reads the replies of the PDP, and what it sends. `permitio_decisions_tests`,
`permitio_tests` and `permitio_authzen_tests` check the replies, the statuses and the requests on
this page.

## Rules

- A call allows only if the reply has the JSON value `true` in the field that the table names.
- A call denies only if that field is `false`. Anything else is `{error, Error}`, so an error never
  looks like a decision.
- The SDK has no fallback value. An application that prefers one matches `{error, _}`, and goes on
  with `false` or an empty list there.
- `result`, `debug` and `query` in a reply are never read. `result` can be `false` while `allow` is
  `true`.
- Names in a reply are matched exactly. A name that is there twice makes the reply invalid.

```erlang
IsAllowed =
    case permitio:check(Client, UserId, ~"read", ~"document:report-7") of
        {ok, Decision} -> Decision;
        {error, #{message := Message}} -> ?LOG_ERROR(~"no decision: ~ts", [Message]), false
    end.
```

## Replies with status 200 to 299

| Call | Reply | Outcome |
| --- | --- | --- |
| `check`, `check_url` | `{"allow": true}`, with any other fields | `{ok, true}` |
| | `{"allow": false}`, with any other fields | `{ok, false}` |
| | `allow` is missing, null, a text, a number, an object or a list | an error |
| | `allow` is only inside `result` or another field, is spelled `Allow`, or is there twice | an error |
| `bulk_check`, `filter_objects` | `{"allow": [...]}` with one decision for each check | each decision, in the order of the checks |
| | More or fewer decisions than checks | an error |
| | One decision that `check` would not accept | an error, for the whole call |
| | `allow` is missing, or is not a list | an error |
| | No checks | `{ok, []}`, and no request |
| `check_in_all_tenants` | `{"allowed_tenants": [...]}`, each `{"allow": true, "tenant": {"key": ...}}` | the tenants, in the order of the reply |
| | An entry with `"allow": false` | the tenant is left out |
| | `{"allowed_tenants": []}` | `{ok, []}` |
| | An entry without a valid `allow` or `tenant`, also if it denies | an error, for the whole call |
| | `allowed_tenants` is missing, or is not a list | an error |
| `get_user_tenants` | `[{"key": ..., "attributes": {...}}]` | the tenants, in the order of the reply |
| | `[]` | `{ok, []}` |
| | A tenant without a key, or a reply that is not a list | an error |
| `get_user_permissions` | An object with `{"permissions": [...]}` for each tenant or resource | the permissions by object |
| | `{}` | `{ok, #{}}` |
| | An entry without a list of texts in `permissions` | an error, for the whole call |
| | The reply is not an object, or has an object twice | an error |
| `get_authorized_users` | `{"resource": ..., "tenant": ..., "users": {...}}`, with a list of assignments for each user | the users who have an assignment |
| | `"users": {}` | no users |
| | A field is missing, or an assignment has no user, tenant, resource or role | an error, for the whole call |
| `permitio_authzen:evaluation` | `{"decision": true}` or `{"decision": false}`, with any other fields | a map with the decision |
| | `decision` is missing, or is not `true` or `false` | an error |
| `permitio_authzen:evaluations` | `{"evaluations": [...]}` with one decision for each question | one map for each question, in the same order |
| | More or fewer decisions than questions, or one that `evaluation` would not accept | an error, for the whole call |
| | No questions | `{ok, []}`, and no request |
| `permitio_authzen:search_subjects`, `search_resources`, `search_actions` | `{"results": [...], "page": {...}}` | the results of every page |
| | A result without its type and ID, or an action without its name | an error, for the whole call |
| | `next_token` is one that an earlier page had | an error |
| Every call | An empty body, HTML, cut JSON, `null`, or text after the JSON | an error |

The error of an invalid reply has the kind `unexpected_response`.

## Decisions in your code

| Code | Outcome |
| --- | --- |
| `{ok, true} = permitio:check(...)` | Goes on only if the PDP allows it |
| `{ok, _} = permitio:check(...)` | **Goes on also if the PDP denies it** |
| `{ok, #{decision := true}} = permitio_authzen:evaluation(...)` | Goes on only if the PDP allows it |
| `{ok, _} = permitio_authzen:evaluation(...)` | **Goes on also if the PDP denies it** |
| `{ok, All} = permitio:bulk_check(...)`, then `lists:all(fun(One) -> One end, All)` | `true` if the PDP allows all, or if there are no checks |
| `if :permitio.check(...)` in Elixir | **Always runs**, because a tuple counts as true. Match `{:ok, true}`. |

If your list can be empty, decide first what that means.

## Other statuses

| Status | Kind of the error | Sent again first |
| --- | --- | --- |
| 300 to 399 | `unexpected_response`. No redirect is followed. | no |
| 401 | `unauthorized` | no |
| 403 | `forbidden`. The PDP has another API key than the client. | no |
| 404 with an empty body, 405 or 501, from `check_in_all_tenants`, `check_url` or `get_local_role_assignments` | The kind of the status. The message says that only the PDP container serves the call, and for `check_in_all_tenants` that `get_user_permissions` works on the cloud PDP. | no |
| Any other 404 | `not_found` | no |
| 422 | `validation` | no |
| 429 | `rate_limited` | yes |
| 500, 502, 503, 504 | `server` | yes |
| Any other status | `api`, or `server` from 500 | no |
| No reply | `connection` | yes, except if a proxy asks for a login |
| No complete reply in time | `timeout` | |

A decision changes nothing, so its POST is safe to send again. All attempts share the time limit of
the call.

## Requests

These arguments give an error of the kind `invalid_argument`, and nothing is sent. The message names
the place, such as `bulk_check: checks[1].resource has no field tennant`.

| Argument | Why |
| --- | --- |
| A key that a map does not have, such as `tennant` in a resource | It must not become a check in the default tenant |
| A key as a text, such as `~"tenant"` in place of `tenant` | The same |
| A blank key, action, tenant or URL | An empty key would turn a check of one object into a check of its whole type |
| `null` or `undefined`, also as `key` or `tenant` | The same. Only `email`, `first_name` and `last_name` of a user can be `null`, and are then left out. |
| A string or an atom as a text | Use a binary, such as `~"alice"` |
| An empty list for `tenants`, `resources` or `resource_types` | Leaving it out asks for everything |

- **Environment.** The PDP decides with the data of the environment that its own API key belongs to.
  `permitio:with_scope/3` does not change where a decision comes from.
- **Keys** are sent unchanged in the JSON body. The text form of a resource ends its type at the first
  colon: `~"document:a:b"` is the object `a:b`.
- **Text** that is not valid UTF-8 is refused, in keys, attributes and contexts.
- **Names** in attributes and contexts can be atoms or binaries. One name as both is refused.
- **Numbers** are sent with all their digits. Send an ID of more than 18 digits as text.
- **Tenant.** A resource without a tenant is checked in the default tenant of the client. The tenant
  is also sent as `tenant` in the context of the resource, unless that context has one of its own.
  `check_in_all_tenants` does not add it there: the PDP puts each tenant only in the tenant field of
  the resource, so the copy would name another one.
  The PDP counts the roles that the user has in the tenant of the request, and does not compare it
  with the tenant of the stored object. Take the tenant from your own data, not from the request of a
  user. `check_in_all_tenants` can return a tenant that the object is not in, for the same reason.
  With the option `default_tenant => none`, a resource without a tenant is refused in `check`,
  `bulk_check`, `filter_objects` and `get_authorized_users`, before anything is sent. One such
  resource refuses a whole `bulk_check` or `filter_objects`. The client does not send the call
  without a tenant, because the cloud PDP decides such a check in the tenant `default`, so it could
  still allow a check whose tenant was forgotten. A `tenant` in a context does not count as the
  tenant of the resource. `check_in_all_tenants` needs no tenant, and then sends none.
  The AuthZEN calls do not add the default tenant. Name it as `tenant` of the resource, which is sent
  as the property `tenant`. For an evaluation without it, the PDP container ignores the roles that
  the subject has in a tenant, and can ignore those on the object too. The cloud PDP decides in the
  tenant `default`. A property with the name `tenant` is refused. The PDP would take it for the
  tenant, so whoever may change a stored attribute of that name could choose the tenant.
- **Attributes** that a call sends count for that call only. In the PDP container, they win over the
  stored attributes of the same name, and over those that your own policy code sets. Two maps under
  one name are merged at every depth: a name that the call leaves out keeps its stored value, and an
  empty map changes nothing. Any other value, also a list or `null`, replaces the stored one as a
  whole.
  A resource from `search_resources` has the stored attributes of the time of the search, and an
  evaluation sends them. Use `Found#{tenant => ~"acme", properties => #{}}`, and the PDP container
  reads the current ones.
- **`email`, `first_name` and `last_name`** of a user, also as properties of an AuthZEN subject, and
  the `context` of a resource are only for your own policy code. Attribute-based rules do not read
  them from the call. To change the email that these rules read, update the user in Permit.
- **Context.** Every call sends the context of the client, merged with that of the call. In
  `bulk_check`, each check has its own. The call wins for a name that both have, and two maps under
  one name are merged in the same way.
- **Empty maps and values that are not set** are left out. The PDP refuses a null in their place.
- **`X-Tenant-ID`** is sent with `check` and `check_url`, so that a proxy can choose between PDPs that
  hold different tenants. The PDP does not read it. A key that a header cannot hold, such as one with
  a space or a letter outside ASCII, is left out of the header, and is still in the body.
- **The function of `filter_objects`** runs in your process, before anything is sent. If it crashes,
  the call crashes in the same way, and does not return an error.

## What the PDP leaves out

- A container that has not loaded its policy yet answers `check_url` with `false`, and
  `check_in_all_tenants` and `get_user_tenants` with an empty list, all with status 200. The SDK
  cannot tell that from a real answer. `check` returns an error then, because the container answers it
  with status 500.
- `check_url` checks the resource type of the URL rule. The parts of the URL are attributes, not the
  key of an object, so roles on one object do not count. The PDP also denies a URL that has two
  values for a query parameter that the rule reads.
- `get_user_tenants` has no tenant in which the user is a member without a role.
- `get_user_permissions` has the permissions from attribute-based rules only if the context has
  `enable_abac_user_permissions` set to `true`, and only for the resource types of the query. Name
  `~"__tenant"` there too, to keep what the roles in tenants allow.
- `tenants` of `get_user_permissions` narrows the result, and is not a permission check. Before you
  use an entry for one tenant, compare the key of its tenant with the key of that tenant.
- `get_authorized_users` and `search_subjects` have a user whom only an attribute-based rule allows
  only if the context has `enable_abac_authorized_users` set to `true`.
- In `get_user_permissions`, `get_authorized_users` and the AuthZEN searches of the PDP container,
  attribute-based rules are decided without the context of the call. If your own policy code makes an
  attribute from the context, a rule on that attribute can decide otherwise there than in `check`.
- `search_subjects` finds nobody for a resource without a tenant.
- `search_resources` does not look at the action. It finds the objects on which the subject has any
  role, so it is not a decision. It leaves out what a role in the tenant allows, as does
  `search_actions`. A result does not name the tenant of the object. Add it before an evaluation. The
  properties of a result are the stored attributes of the object. The client leaves out one that is
  called `tenant`, because an evaluation would take it for the tenant.
- `search_actions` for a whole type has each action that the subject may do on at least one object of
  the type. The PDP container can find nothing for a resource with a tenant.
- The cloud PDP does not evaluate attribute-based rules, and does not say so.
