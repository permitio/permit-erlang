# The HTTP client

The SDK has its own small HTTP/1.1 client on `gen_tcp` and `ssl`, which are parts of Erlang/OTP. It
adds no other library to your application, and it does not use or change `httpc` and its settings.

## Processes and connections

`permitio:start_link/1` starts one process, the client. It holds the settings and hands out the
connections. A call runs in the process that makes it: it builds the request there, and it reads the
JSON of the reply there. So a slow call or a large reply does not hold up other calls.

Each connection is a process of its own, which is linked to the client:

- **One connection for each call in progress.** The Permit API and the PDP have separate ones. After
  a call, its connection stays open for the next one. After 30 seconds without a call it is closed.
- **No limit.** 1000 calls at the same time open 1000 connections. If your application can start that
  many, limit the number of your own processes.
- **Used again only after a complete exchange.** If a reply was cut, if something came after it, or
  if it came before the whole request was sent, the client closes the connection and opens another.
- **If your process ends during a call**, its connection is closed. The server may still carry out
  the request.
- **`permitio:stop/1` closes all connections.** A call that is running then returns an error of the
  kind `closed`, and the server may have carried out its request.

If a host name has several addresses, the client tries those of IPv4 first and then those of IPv6.

If you stop the process that called `start_link/1`, the client ends with it. A supervisor starts the
client again after a crash, and a client with a name has the same name then.

## Replies

- **At most 64 MiB for a successful reply.** A longer one is an error of the kind
  `unexpected_response`. The whole reply is read before the call returns, and as Erlang terms it
  needs several times its size in the memory of your process. Read long lists in pages.
- **At most 64 KiB for the headers of a reply.** With more, the error is of the same kind.
- **No compression**, so the limits count the bytes that your application gets.
- **No redirects.** A redirect is an error of the kind `unexpected_response`, so the API key goes
  only to the URLs in your settings.
- **Numbers are exact.** An integer in a reply keeps all its digits.

## Time limits

`timeout` counts for the whole call: finding the project and environment of the API key, opening a
connection, all attempts, the waits between them, and the body of the reply. When it is over, the
call returns an error of the kind `timeout`, also in the middle of a reply, and closes the
connection.

There is no other limit for opening a connection. If an address does not answer at all, the first
attempt can use the whole time, and the request is not sent again. `api_timeout` and `pdp_timeout`
set the limit for one of the two servers. Calls that go through the PDP with the option
`facts_via_pdp` have the limit `api_timeout`, because the PDP sends them on to the API.
`permitio:with_timeout/2` returns a view with another limit for both:

```erlang
Quick = permitio:with_timeout(Client, 500),
{ok, IsAllowed} = permitio:check(Quick, UserId, ~"read", ~"document").
```

A limit of more than 30 days counts as 30 days.

## Sending a request again

The client sends a request again only if that is safe for the operation:

| Operation | Sent again after |
| --- | --- |
| Reads, checks, deletes, and others that can be done twice, such as assigning a role or creating a relationship tuple | Status 429, 500, 502, 503 and 504, and a failed or lost connection |
| Most calls that create or update something | Status 429, because the server did not start the work |
| `permitio_users:sync` | As the first row, and status 409 |
| `permitio_api_keys:rotate_secret` | Never |

- After a status from 500, or a connection that was lost during a request, the server may have done
  the work. So the operations of the first row are then also sent again after status 409, and a
  delete of one object that finds nothing succeeds. The client can't tell then whether the earlier
  attempt deleted it, or the key or the environment was wrong.
- Other removals, such as `permitio_users:unassign_role` and `permitio_role_assignments:unassign`,
  return an error of the kind `not_found` in this case, although the earlier attempt may have worked.
  So does a delete that your application itself repeats after an error.
- A call that reached its time limit is never sent again.
- `max_retries` is the number of further requests. The default is 3, and 0 turns them off.
- The client waits as long as a `Retry-After` header asks. If that is more than a minute, or more
  than the time that is left, the call returns the error at once.
- Without that header, the wait is random: up to 200 milliseconds before the first repeat, and up to
  twice as long before each further one, but never more than `max_backoff`.
- An error of the kind `connection` or `timeout` does not say whether the server did the work. If a
  `create` fails like that, look whether the object exists before you create it again.
- A server that refuses a very large request may close the connection before it has read all of it.
  Its status can then be lost, and the error has the kind `connection`. So split a list with many
  thousands of checks into several calls.

## Proxies

The client uses a proxy only if you name one, for each of the two servers:

```erlang
{ok, _} = permitio:start_link(#{
    name => my_permit,
    pdp_url => ~"https://pdp.example.com",
    api_proxy => ~"http://proxy.example.com:3128"
}).
```

- The environment variables `https_proxy` and `no_proxy` are not read.
- The URL of the proxy has the form `http://host:port`. A proxy that needs a login is not supported:
  the call returns an error of the kind `connection` at once, and does not try again.
- `api_proxy` needs an `api_url` with `https:` and a host name, and `pdp_proxy` the same for
  `pdp_url`. The proxy passes the TLS connection on, so it never sees the API key. With an `http:`
  URL it would, so the client does not start with these settings.

## TLS

The client always checks the certificate of the server and its name. There is no option that turns
this off. The versions and ciphers of TLS are the defaults of the `ssl` application of your
Erlang/OTP.

The client trusts the certificate authorities of the system. If your PDP has a certificate from an
authority of your own, give the client that authority as a PEM file:

```erlang
{ok, _} = permitio:start_link(#{
    name => my_permit,
    pdp_url => ~"https://pdp.example.com",
    ca_file => ~"/etc/ssl/my-ca.pem"
}).
```

- **`ca_file` replaces the authorities of the system**, for the PDP and for the Permit API. If only
  the PDP has a certificate from your authority, add the certificates of the system to the file.
- The file needs the certificate of the authority. A server certificate that signs itself does not
  work.
- The client reads the file when it starts. Restart it after a change of the file.

## Release upgrades

Replacing the code of the SDK in a running client, as `relup` does, is not supported in 1.x. Stop the
client before the upgrade, and start it afterwards.
