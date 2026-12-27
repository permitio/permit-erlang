-module(proxy_configs_example).
-moduledoc """
Lets the Permit proxy call a service with its token, for users who may read a document.

The environment needs the resource `document` with the action `read`. The variable `REPORTS_TOKEN`
has the token of the service.
""".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    Token = list_to_binary(os:getenv("REPORTS_TOKEN", "the-token-of-reports")),
    {ok, #{mapping_rules := Rules, secret := Secret}} = permitio_proxy_configs:create(Permit, #{
        key => ~"reports",
        name => ~"Reports",
        secret => {bearer, Token},
        mapping_rules => [rule(~"get", ~"read")]
    }),
    %% A rule without an action does not have this field, and a pattern with it would skip the rule.
    [
        io:format("~ts ~ts has the action ~ts on ~ts~n", [
            Method, Url, maps:get(action, Rule, ~"none"), Resource
        ])
     || #{http_method := Method, url := Url, resource := Resource} = Rule <- Rules
    ],
    %% The credential in a reply is a function, so that no print shows it by accident.
    io:format("the credential prints as ~p~n", [Secret]),

    %% A rule is added to the others. The user name and password replace the token.
    {ok, #{auth_mechanism := Mechanism}} = permitio_proxy_configs:update(Permit, ~"reports", #{
        secret => {basic, ~"reports", Token}, mapping_rules => [rule(~"head", ~"read")]
    }),
    io:format("the proxy now sends the credential as ~ts~n", [Mechanism]),

    {ok, Keys} = permitio_pages:fold(
        fun(#{key := Key}, Keys) -> [Key | Keys] end, [], permitio_proxy_configs:all(Permit)
    ),
    io:format("the proxy configs are ~p~n", [Keys]),
    permitio_proxy_configs:delete(Permit, ~"reports").

rule(Method, Action) ->
    #{
        http_method => Method,
        url => ~"https://reports.example.com/documents",
        resource => ~"document",
        action => Action
    }.
