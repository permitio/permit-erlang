-module(access_requests_example).
-moduledoc """
Asks for a role as one user, and approves the request as another user.

The environment needs the Elements configuration `document-access` with the role `editor`, and the
users `alice` and `dana` in the tenant `engineering`. Dana has a role with the level 1 in the
configuration. All functions for access requests are early access.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    Alice = #{config => ~"document-access", user => ~"alice", tenant => ~"engineering"},
    {ok, #{id := Id}} = permitio_access_requests:create(Permit, Alice, #{
        details => #{role => ~"editor", tenant => ~"engineering"},
        reason => ~"I write the minutes this month"
    }),
    {ok, #{items := Pending}} = permitio_access_requests:list(Permit, Alice, #{
        status => ~"pending"
    }),
    io:format("alice waits for ~p requests~n", [length(Pending)]),
    approve(Permit, Alice#{user := ~"dana"}, Id).

approve(Permit, Reviewer, Id) ->
    Review = #{reviewer_comment => ~"Until the end of the month"},
    case permitio_access_requests:approve(Permit, Reviewer, Id, Review) of
        {ok, #{status := Status}} ->
            io:format("the request is ~ts~n", [Status]);
        {error, #{kind := forbidden}} ->
            io:format("dana may not approve this request, or it is not pending~n");
        %% The request can be approved in spite of the error, so do not just repeat the call.
        {error, #{message := Message}} ->
            io:format("read the request before you try again: ~ts~n", [Message])
    end.
