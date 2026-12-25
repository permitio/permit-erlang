-module(permitio_examples_tests).
-moduledoc false.
%% Runs the files of examples, and the code of docs/adding-operations.md.
-include_lib("eunit/include/eunit.hrl").

-define(GUIDE, "docs/adding-operations.md").

%% A server answers with the replies of the wire cases, so an example cannot rely on what it wrote.
examples_run_test_() ->
    Plan = permitio_replies:plan(),
    [
        {File,
            {timeout, 30, fun() ->
                Module = list_to_atom(filename:basename(File, ".erl")),
                permitio_fixture:run(Plan, fun(Client, _) ->
                    permitio_replies:without_errors(fun() -> Module:run(Client) end)
                end)
            end}}
     || File <- filelib:wildcard("examples/*.erl")
    ].

%% The login of the wire cases is a refused one.
elements_example_lists_in_the_tenant_of_the_login_test() ->
    Login = #{redirect_url => ~"https://example.com", element_bearer_token => ~"elements-token"},
    Plan = [{reply, 200, Login}, {reply, 200, #{data => []}}],
    permitio_fixture:run(Plan, fun(Client, Stub) ->
        ok = elements_example:run(Client),
        Path = ~"/v2/elements/p/e/config/document-access/access_requests",
        ?assertEqual(
            [
                {~"POST", ~"/v2/auth/elements_login_as", #{
                    ~"user_id" => ~"alice", ~"tenant_id" => ~"engineering"
                }},
                {~"GET", <<Path/binary, "?tenant=engineering&page=1&per_page=100">>, none}
            ],
            permitio_fixture:sent(Stub)
        )
    end).

each_service_has_an_example_test_() ->
    {ok, Text} = file:read_file("api-specs/ir.json"),
    #{~"operations" := Operations} = json:decode(Text),
    [
        {Name, ?_assert(filelib:is_regular("examples/" ++ Name ++ "_example.erl"))}
     || Service <- lists:usort([Service || #{~"service" := Service} <- Operations]),
        Name <- [example_of(Service)]
    ].

example_of(~"permit") ->
    "check";
example_of(~"authZen") ->
    "authzen";
example_of(Service) ->
    string:lowercase(re:replace(Service, "[A-Z]", "_&", [global, {return, list}])).

%% The guide writes the module of the users. It gets another name here, because the SDK has it.
guide_test_() ->
    {ok, Page} = file:read_file(?GUIDE),
    Renamed = binary:replace(Page, ~"permitio_users", ~"permitio_guide", [global]),
    Modules = [
        begin
            {ok, #{module := Module, beam := Beam}} = permitio_markdown:compile(Block),
            {module, Module} = code:load_binary(Module, ?GUIDE, Beam),
            Module
        end
     || {~"erlang", _, _} = Block <- permitio_markdown:blocks(Renamed)
    ],
    [
        ?_assertEqual([permitio_guide, permitio_guide_tests], Modules),
        [
            {atom_to_list(Name), fun Module:Name/0}
         || Module <- Modules,
            {Name, 0} <- Module:module_info(exports),
            lists:suffix("_test", atom_to_list(Name))
        ],
        {"a call that waits", fun() ->
            Options = #{scope => unset, facts_via_pdp => true},
            permitio_fixture:run(Options, permitio_replies:plan(), fun(Client, Stub) ->
                Waiting = permitio:wait_for_sync(Client, 1_500),
                {ok, _} = permitio_guide:update(Waiting, ~"a", #{first_name => ~"Ann"}),
                ?assertMatch([{~"PATCH", ~"/facts/users/a", _}], permitio_fixture:sent(Stub)),
                ?assertEqual([~"1.5"], permitio_fixture:header(Stub, ~"x-wait-timeout"))
            end)
        end},
        {"the other functions", fun() ->
            permitio_fixture:run(permitio_replies:plan(), fun(Client, _) ->
                {ok, #{items := [User]}} = permitio_guide:list(Client),
                {ok, [User]} = permitio_pages:to_list(permitio_guide:all(Client, #{role => ~"a"})),
                {ok, User} = permitio_guide:get(Client, ~"a"),
                ?assertEqual(ok, permitio_guide:delete(Client, ~"a"))
            end)
        end}
    ].
