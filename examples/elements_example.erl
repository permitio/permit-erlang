-module(elements_example).
-moduledoc """
Logs a user in to Permit Elements, and reads the access requests that the user can see in the
tenant of the login.

The environment needs the user `alice` in the tenant `engineering`, and the Elements configuration
`document-access`. The functions for access requests are early access.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    case permitio_elements:login_as(Permit, ~"alice", ~"engineering") of
        {ok, #{error := null, redirect_url := Url, elements_token := Token}} ->
            send_to_the_browser(Url),
            access_requests(Permit, Token);
        {ok, #{error := Reason, error_code := Code}} ->
            io:format("Elements refused the login: ~ts (~p)~n", [Reason, Code]);
        {error, #{message := Message}} ->
            io:format("no login: ~ts~n", [Message])
    end.

%% A login route answers with a redirect to `Url()`. The URL logs the user in, so do not print it.
send_to_the_browser(Url) ->
    io:format("the redirect has ~p characters~n", [string:length(Url())]).

access_requests(Permit, Token) ->
    Requests = permitio_elements:all_access_requests(Permit, ~"document-access", Token, #{
        tenant => ~"engineering"
    }),
    case permitio_pages:to_list(Requests) of
        {ok, Found} ->
            [
                io:format("~ts asked for the role ~ts: ~ts~n", [User, Role, Status])
             || #{requesting_user_id := User, details := #{role := Role}, status := Status} <- Found
            ],
            ok;
        {error, #{message := Message}} ->
            io:format("no access requests: ~ts~n", [Message])
    end.
