-module(permitio_config_tests).

-include_lib("eunit/include/eunit.hrl").

-define(KEY, ~"permit_key_FAKEFAKEFAKE").
-define(DAYS_30, 30 * 24 * 60 * 60 * 1000).

%% Defaults and order

has_defaults_test() ->
    {Settings, Endpoints, Names} = without_variables(fun() ->
        permitio_config:read(#{api_key => ?KEY, api_url => ~"http://127.0.0.1:1"})
    end),
    ?assertEqual([], Names),
    ?assertEqual(
        #{
            secrets => [?KEY],
            api => #{
                kind => api,
                url => ~"http://127.0.0.1:1",
                host => ~"127.0.0.1:1",
                path => ~"",
                is_cloud => false,
                is_loopback => true
            },
            pdp => #{
                kind => pdp,
                url => ~"http://localhost:7766",
                host => ~"localhost:7766",
                path => ~"",
                is_cloud => false,
                is_loopback => true
            },
            timeouts => #{api => 30000, pdp => 30000},
            max_retries => 3,
            max_backoff => 5000,
            scope => none,
            default_tenant => ~"default",
            context => #{},
            facts_via_pdp => false,
            wait_for_sync => none,
            logger => none
        },
        permitio_hidden:reveal(Settings)
    ),
    ?assertEqual(
        #{
            api => #{scheme => http, host => {127, 0, 0, 1}, port => 1, key => ?KEY, tls => []},
            pdp => #{scheme => http, host => "localhost", port => 7766, key => ?KEY, tls => []}
        },
        permitio_hidden:reveal(Endpoints)
    ).

asks_the_api_of_permit_by_default_test() ->
    with_ssl(fun() ->
        {#{api := Api}, #{api := Endpoint}, []} = without_variables(fun() ->
            permitio_config:read(#{api_key => ?KEY})
        end),
        ?assertMatch(#{url := ~"https://api.permit.io", host := ~"api.permit.io"}, Api),
        ?assertMatch(#{scheme := https, host := "api.permit.io", port := 443}, Endpoint)
    end).

takes_the_option_then_the_variable_then_the_default_test_() ->
    Read = fun(Options) ->
        {#{api := #{url := Api}, pdp := #{url := Pdp}}, #{api := #{key := Key}}, _} =
            permitio_config:read(Options),
        {Key(), Api, Pdp}
    end,
    Variables = #{
        "PERMIT_API_KEY" => "variable",
        "PERMIT_API_URL" => "http://api:1",
        "PERMIT_PDP_URL" => "http://pdp:2"
    },
    Options = #{api_key => ~"option", api_url => "http://api:3", pdp_url => ~"http://pdp:4"},
    [
        ?_assertEqual(
            {~"variable", ~"http://api:1", ~"http://pdp:2"},
            with_variables(Variables, fun() -> Read(#{}) end)
        ),
        ?_assertEqual(
            {~"option", ~"http://api:3", ~"http://pdp:4"},
            with_variables(Variables, fun() -> Read(Options) end)
        ),
        {"an empty variable is not set",
            ?_assertEqual(
                {~"option", ~"http://api:3", ~"http://localhost:7766"},
                with_variables(
                    #{"PERMIT_API_KEY" => "", "PERMIT_API_URL" => "", "PERMIT_PDP_URL" => ""},
                    fun() -> Read(maps:remove(pdp_url, Options)) end
                )
            )}
    ].

%% The key

refuses_a_missing_key_test_() ->
    Text = ~"there is no API key. Give the option api_key, or set PERMIT_API_KEY",
    [
        {Title,
            ?_assertThrow(
                {invalid_argument, Text},
                with_variables(Variables, fun() -> permitio_config:read(#{}) end)
            )}
     || {Title, Variables} <- [
            {"no variable", #{}}, {"an empty variable", #{"PERMIT_API_KEY" => ""}}
        ]
    ].

accepts_a_key_as_text_or_in_a_function_test_() ->
    [
        {Title, fun() ->
            {#{secrets := [Secret]}, #{api := #{key := Api}, pdp := #{key := Pdp}}, _} =
                read(#{api_key => Given}),
            ?assertEqual([?KEY, ?KEY, ?KEY], [Secret(), Api(), Pdp()])
        end}
     || {Title, Given} <- [
            {"a binary", ?KEY},
            {"a string", binary_to_list(?KEY)},
            {"a function", fun() -> ?KEY end},
            {"a function that returns a string", fun() -> binary_to_list(?KEY) end}
        ]
    ].

refuses_a_wrong_key_without_showing_it_test_() ->
    Characters =
        ~"the option api_key has a space, a line break or another character that no key has",
    [
        {Title, ?_assertEqual(Text, refused(#{api_key => Given}))}
     || {Title, Given, Text} <- [
            {"empty", ~"", ~"the option api_key is empty"},
            {"empty string", "", ~"the option api_key is empty"},
            {"a line break at the end", ~"FAKE\n", Characters},
            {"a line break inside", ~"FAKE\r\nX: y", Characters},
            {"a space", ~"FAKE FAKE", Characters},
            {"a letter that is not ASCII", ~"FAKÉ", Characters},
            {"a control character", <<"FAKE", 0>>, Characters},
            {"no UTF-8", <<"FAKE", 255>>, ~"the option api_key is not valid UTF-8"},
            {"an atom", fake, ~"the option api_key must be text"},
            {"a number in a function", fun() -> 1 end, ~"the option api_key must be text"}
        ]
    ].

names_the_variable_of_a_wrong_value_test_() ->
    [
        ?_assertThrow(
            {invalid_argument, Text},
            with_variables(maps:merge(#{"PERMIT_API_KEY" => "key"}, Variables), fun() ->
                permitio_config:read(#{api_url => ~"http://localhost:1"})
            end)
        )
     || {Variables, Text} <- [
            {
                #{"PERMIT_API_KEY" => "a\n"},
                ~"PERMIT_API_KEY has a space, a line break or another character that no key has"
            },
            {#{"PERMIT_PDP_URL" => "pdp:7766"}, wrong_url(~"PERMIT_PDP_URL")}
        ]
    ].

%% Servers

reads_a_url_test_() ->
    [
        {Given, fun() ->
            {#{pdp := Server}, #{pdp := Endpoint}, _} = read(#{pdp_url => Given}),
            ?assertEqual(
                {Url, Path, IsLoopback}, {
                    maps:get(url, Server), maps:get(path, Server), maps:get(is_loopback, Server)
                }
            ),
            ?assertEqual({Host, Port}, {maps:get(host, Endpoint), maps:get(port, Endpoint)}),
            <<"http://", Name/binary>> = Url,
            ?assertEqual(Name, maps:get(host, Server))
        end}
     || {Given, Url, Path, Host, Port, IsLoopback} <- [
            {"http://localhost", ~"http://localhost", ~"", "localhost", 80, true},
            {"http://pdp:80", ~"http://pdp", ~"", "pdp", 80, false},
            {"http://pdp:", ~"http://pdp", ~"", "pdp", 80, false},
            {"HTTP://PDP:7766/", ~"http://pdp:7766", ~"", "pdp", 7766, false},
            {"http://pdp:65535///", ~"http://pdp:65535", ~"", "pdp", 65535, false},
            {"http://pdp/a/b.c/", ~"http://pdp", ~"/a/b.c", "pdp", 80, false},
            {"http://pdp/a%2Fb", ~"http://pdp", ~"/a%2Fb", "pdp", 80, false},
            {"http://my_pdp-1.example.com.", ~"http://my_pdp-1.example.com.", ~"",
                "my_pdp-1.example.com.", 80, false},
            {"http://127.0.0.2:1", ~"http://127.0.0.2:1", ~"", {127, 0, 0, 2}, 1, true},
            {"http://10.0.0.1", ~"http://10.0.0.1", ~"", {10, 0, 0, 1}, 80, false},
            {"http://[0::1]:7766/x", ~"http://[::1]:7766", ~"/x", {0, 0, 0, 0, 0, 0, 0, 1}, 7766,
                true},
            {"http://[FE80::1]", ~"http://[fe80::1]", ~"", {65152, 0, 0, 0, 0, 0, 0, 1}, 80, false}
        ]
    ].

refuses_a_wrong_url_without_showing_it_test_() ->
    [
        {
            lists:flatten(io_lib:format("~tp", [Given])),
            ?_assertEqual(wrong_url(~"the option api_url"), refused(#{api_url => Given}))
        }
     || Given <- [
            "",
            "api.permit.io",
            "api.permit.io:443",
            "//api.permit.io",
            "ftp://api.permit.io",
            "http:api.permit.io",
            "http://",
            "http:///path",
            "http://user@api.permit.io",
            "http://user:secret@api.permit.io",
            "http://@api.permit.io",
            "http://api.permit.io?a=b",
            "http://api.permit.io?",
            "http://api.permit.io/#a",
            "http://api.permit.io:0",
            "http://api.permit.io:65536",
            "http://api.permit.io:-1",
            "http://api.permit.io:a",
            "http://api.permit.io/a//b",
            "http://api.permit.io/a/../b",
            "http://api.permit.io/a/..",
            "http://api.permit.io/%2E%2e/b",
            "http://api.permit.io/.%2e",
            "http://api.permit.io/./b",
            "http://api.permit.io/%zz",
            "http://api.permit.io/%2",
            "http://api permit.io",
            "http://api.permit.io\n",
            "http://api.permit.io/a\r\nX: y",
            "http://api..permit.io",
            "http://.permit.io",
            "http://api,permit.io",
            "http://ap%69.permit.io",
            "http://127.1",
            "http://1.2.3.4.5",
            "http://2130706433",
            "http://[::1",
            "http://[1.2.3.4]",
            ~"http://ápi.permit.io"
        ]
    ].

refuses_a_url_that_is_no_text_test_() ->
    [
        ?_assertEqual(~"the option pdp_url must be text", refused(#{pdp_url => pdp})),
        ?_assertEqual(~"the option pdp_url must be text", refused(#{pdp_url => #{}})),
        ?_assertEqual(
            ~"the option pdp_url is not valid UTF-8", refused(#{pdp_url => <<"http://pdp", 255>>})
        )
    ].

knows_the_cloud_pdp_test_() ->
    with_ssl_(fun() ->
        [
            ?_assertMatch({#{pdp := #{is_cloud := IsCloud}}, _, _}, read(#{pdp_url => Url}))
         || {Url, IsCloud} <- [
                {~"https://cloudpdp.api.permit.io", true},
                {~"https://CloudPDP.api.permit.io.", true},
                {~"https://cloudpdp.api.permit.io.example.com", false},
                {~"http://localhost:7766", false}
            ]
        ]
    end).

%% TLS

uses_the_certificates_of_the_system_only_for_https_test() ->
    with_ssl(fun() ->
        {_, #{api := Api, pdp := Pdp}, _} = read(#{pdp_url => ~"https://pdp"}),
        [{cacerts, System}] = maps:get(tls, Pdp),
        ?assertEqual(public_key:cacerts_get(), System),
        ?assertEqual([{cacerts, System}], maps:get(tls, Api)),
        {_, #{pdp := Plain}, _} = read(#{}),
        ?assertEqual([], maps:get(tls, Plain))
    end).

reads_a_file_with_certificates_test() ->
    with_ssl(fun() ->
        Certificates = [certificate("One"), certificate("Two")],
        with_file(pem(Certificates), fun(File) ->
            {_, #{pdp := Pdp}, _} = read(#{pdp_url => ~"https://pdp", ca_file => File}),
            ?assertEqual([{cacerts, Certificates}], maps:get(tls, Pdp)),
            {_, #{pdp := Same}, _} = read(#{
                pdp_url => ~"https://pdp", ca_file => unicode:characters_to_binary(File)
            }),
            ?assertEqual(Pdp#{key := none}, Same#{key := none})
        end)
    end).

refuses_a_file_without_good_certificates_test_() ->
    Good = pem([certificate("One")]),
    Broken = ~"-----BEGIN CERTIFICATE-----\nAAAA\n-----END CERTIFICATE-----\n",
    [
        {Title, fun() ->
            with_file(Content, fun(File) ->
                ?assertEqual(
                    ~"the option ca_file must be a file with certificates in the format PEM",
                    refused(#{ca_file => File})
                )
            end)
        end}
     || {Title, Content} <- [
            {"empty", ~""},
            {"other text", ~"not a certificate"},
            {"binary", <<255, 0, 1>>},
            {"cut", binary:part(Good, 0, byte_size(Good) - 40)},
            {"broken", Broken},
            {"one good and one broken", <<Good/binary, Broken/binary>>},
            {"another kind", ~"-----BEGIN PUBLIC KEY-----\nAAAA\n-----END PUBLIC KEY-----\n"}
        ]
    ].

refuses_a_file_that_cannot_be_read_test_() ->
    [
        ?_assertEqual(Text, refused(#{ca_file => Given}))
     || {Given, Text} <- [
            {"/no/such/file", ~"the option ca_file cannot be read: no such file or directory"},
            {~"/no/such/file", ~"the option ca_file cannot be read: no such file or directory"},
            {"/", ~"the option ca_file cannot be read: illegal operation on a directory"},
            {ca, ~"the option ca_file must be the name of a file"},
            {[{}], ~"the option ca_file cannot be read: bad argument"}
        ]
    ].

needs_the_application_ssl_for_https_test() ->
    #{level := Level} = logger:get_primary_config(),
    WasRunning = lists:keymember(ssl, 1, application:which_applications()),
    %% The VM logs the end of an application.
    ok = logger:set_primary_config(level, none),
    _ = application:stop(ssl),
    try
        ?assertEqual(
            ~"the application ssl is not running. Start the application permitio first",
            refused(#{pdp_url => ~"https://pdp"})
        ),
        ?assertMatch({#{}, #{}, []}, read(#{}))
    after
        _ = [{ok, _} = application:ensure_all_started(ssl) || WasRunning],
        ok = logger:set_primary_config(level, Level)
    end.

%% Proxies

takes_a_proxy_for_each_server_test() ->
    with_ssl(fun() ->
        {_, #{api := Api, pdp := Pdp}, _} = read(#{
            api_url => ~"https://api",
            pdp_url => ~"https://pdp",
            api_proxy => "http://proxy.example.com",
            pdp_proxy => ~"http://10.0.0.1:3128/"
        }),
        ?assertMatch(#{proxy := {"proxy.example.com", 80}}, Api),
        ?assertMatch(#{proxy := {{10, 0, 0, 1}, 3128}}, Pdp)
    end).

refuses_a_wrong_proxy_test_() ->
    Like = ~"the option pdp_proxy must be like http://proxy.example.com:3128",
    Name =
        <<
            "the option pdp_proxy needs a URL of the server with a host name, ",
            "and not with an IP address"
        >>,
    with_ssl_(fun() ->
        [
            {Title, ?_assertEqual(Text, refused(#{pdp_url => Url, pdp_proxy => Proxy}))}
         || {Title, Url, Proxy, Text} <- [
                {"for http", ~"http://pdp", ~"http://proxy:1", <<
                    "the option pdp_proxy needs an https: URL of the server, ",
                    "because a proxy can read what goes over http:"
                >>},
                {"for an IP address", ~"https://10.0.0.1", ~"http://proxy:1", Name},
                {"for an IPv6 address", ~"https://[::1]", ~"http://proxy:1", Name},
                {"over https", ~"https://pdp", ~"https://proxy:1", Like},
                {"with a path", ~"https://pdp", ~"http://proxy:1/a", Like},
                {"without a scheme", ~"https://pdp", ~"proxy:1",
                    wrong_url(~"the option pdp_proxy")},
                {"with a login", ~"https://pdp", ~"http://user:secret@proxy:1",
                    wrong_url(~"the option pdp_proxy")}
            ]
        ]
    end).

%% Limits

reads_the_time_limits_test_() ->
    [
        ?_assertMatch({#{timeouts := Expected}, _, _}, read(Options))
     || {Options, Expected} <- [
            {#{timeout => 1}, #{api => 1, pdp => 1}},
            {#{timeout => 5, api_timeout => 6}, #{api => 6, pdp => 5}},
            {#{pdp_timeout => 7}, #{api => 30000, pdp => 7}},
            {#{timeout => 1 bsl 70}, #{api => ?DAYS_30, pdp => ?DAYS_30}}
        ]
    ].

refuses_a_wrong_time_limit_test_() ->
    [
        ?_assertEqual(
            iolist_to_binary([
                ~"the option ",
                atom_to_binary(Name),
                ~" must be a positive number of milliseconds"
            ]),
            refused(#{Name => Value})
        )
     || Name <- [timeout, api_timeout, pdp_timeout], Value <- [0, -1, 1.0, infinity, ~"1"]
    ].

reads_how_often_to_repeat_test_() ->
    [
        ?_assertMatch({#{max_retries := Retries, max_backoff := Backoff}, _, _}, read(Options))
     || {Options, Retries, Backoff} <- [
            {#{max_retries => 0, max_backoff => 0}, 0, 0},
            {#{max_retries => 1000}, 1000, 5000},
            {#{max_backoff => 3600001}, 3, 3600000}
        ]
    ].

refuses_a_wrong_number_of_repeats_test_() ->
    [
        ?_assertEqual(
            <<"the option ", (atom_to_binary(Name))/binary, " must be an integer from 0">>,
            refused(#{Name => Value})
        )
     || Name <- [max_retries, max_backoff], Value <- [-1, 1.0, infinity]
    ].

%% Scope, tenant and context

reads_the_scope_test_() ->
    [
        ?_assertMatch({#{scope := Expected}, _, _}, read(#{scope => Given}))
     || {Given, Expected} <- [
            {#{project => ~"p"}, #{project => ~"p", environment => null}},
            {#{project => ~"p", environment => ~"e"}, #{project => ~"p", environment => ~"e"}}
        ]
    ].

refuses_a_wrong_scope_test_() ->
    [
        {
            lists:flatten(io_lib:format("~tp", [Given])),
            ?_assertEqual(Text, refused(#{scope => Given}))
        }
     || {Given, Text} <- [
            {~"p", ~"the option scope must be a map"},
            {#{}, ~"the option scope needs the field project"},
            {#{environment => ~"e"}, ~"the option scope needs the field project"},
            {#{project => ~"p", env => ~"e"}, ~"the option scope has no field env"},
            {
                #{~"project" => ~"p"},
                ~"the option scope needs the atom project as a key, not a text"
            },
            {#{project => ~" "}, ~"the option scope.project is blank"},
            {
                #{project => ~"p", environment => null},
                ~"the option scope.environment must be text as a binary, such as ~\"alice\""
            }
        ]
    ].

refuses_a_scope_that_changes_the_path_test_() ->
    [
        {binary_to_list(Given), fun() ->
            Text = refused(#{scope => #{project => ~"p", environment => Given}}),
            ?assertMatch(<<"the option scope.environment ", _/binary>>, Text)
        end}
     || Given <- [~"..", ~"a/b", ~"a\\b", ~"a?b", ~"a#b", ~"a%2Fb", ~"a;"]
    ].

reads_the_default_tenant_test_() ->
    [
        ?_assertMatch({#{default_tenant := none}, _, _}, read(#{default_tenant => none})),
        ?_assertMatch({#{default_tenant := ~"t"}, _, _}, read(#{default_tenant => ~"t"})),
        ?_assertEqual(
            ~"the option default_tenant is blank", refused(#{default_tenant => ~""})
        ),
        ?_assertEqual(
            ~"the option default_tenant must be text as a binary, such as ~\"alice\"",
            refused(#{default_tenant => null})
        )
    ].

hides_the_context_test() ->
    {#{context := Context}, _, _} = read(#{context => #{a => #{b => [1, ~"FAKE"]}}}),
    ?assertEqual(#{~"a" => #{~"b" => [1, ~"FAKE"]}}, Context()).

refuses_a_wrong_context_test_() ->
    [
        ?_assertEqual(~"the option context must be a map", refused(#{context => [{a, 1}]})),
        ?_assertMatch(<<"the option context", _/binary>>, refused(#{context => #{a => {1, 2}}}))
    ].

%% Facts through the PDP

reads_how_long_to_wait_test_() ->
    [
        ?_assertMatch(
            {#{facts_via_pdp := true, wait_for_sync := Expected}, _, _},
            read(#{facts_via_pdp => true, wait_for_sync => Given})
        )
     || {Given, Expected} <- [
            {0, {0, default}},
            {500, {500, default}},
            {{500, fail}, {500, fail}},
            {{500, ignore}, {500, ignore}},
            {1 bsl 70, {?DAYS_30, default}},
            {{1 bsl 70, fail}, {?DAYS_30, fail}}
        ]
    ].

refuses_a_wrong_wait_test_() ->
    Shape = <<
        "the option wait_for_sync must be a number of milliseconds, alone or as {Wait, ignore} or ",
        "{Wait, fail}"
    >>,
    Alone = <<
        "the option wait_for_sync needs the option facts_via_pdp, because only the PDP container ",
        "waits"
    >>,
    [
        {lists:flatten(io_lib:format("~tp", [Options])), ?_assertEqual(Text, refused(Options))}
     || {Options, Text} <- [
            {#{facts_via_pdp => true, wait_for_sync => -1}, Shape},
            {#{facts_via_pdp => true, wait_for_sync => 0.5}, Shape},
            {#{facts_via_pdp => true, wait_for_sync => {1, default}}, Shape},
            {#{facts_via_pdp => true, wait_for_sync => {fail, 1}}, Shape},
            {#{wait_for_sync => 1}, Alone},
            {#{facts_via_pdp => false, wait_for_sync => 1}, Alone},
            {#{facts_via_pdp => yes}, ~"the option facts_via_pdp must be true or false"},
            {
                #{facts_via_pdp => yes, wait_for_sync => 1},
                ~"the option facts_via_pdp must be true or false"
            }
        ]
    ].

%% Other options

reads_the_name_and_the_logger_test() ->
    Logger = fun logger:log/2,
    ?assertMatch({#{logger := Logger}, _, [permit]}, read(#{logger => Logger, name => permit})).

refuses_other_options_test_() ->
    Logger = <<
        "the option logger must be a function of a level and a report, such as fun logger:log/2"
    >>,
    [
        ?_assertEqual(Text, refused(Options))
     || {Options, Text} <- [
            {#{name => ~"permit"}, ~"the option name must be an atom"},
            {#{name => undefined}, ~"the option name is not set. Leave it out"},
            {#{name => null}, ~"the option name is not set. Leave it out"},
            {#{name => nil}, ~"the option name is not set. Leave it out"},
            {
                #{logger => fun logger:log/3},
                Logger
            },
            {
                #{logger => logger},
                Logger
            },
            {#{tenant => ~"t"}, ~"the map of options has no field tenant"},
            {#{~"timeout" => 1}, ~"the map of options needs the atom timeout as a key, not a text"}
        ]
    ].

refuses_options_that_are_no_map_test_() ->
    [
        ?_assertThrow({invalid_argument, ~"the options must be a map"}, permitio_config:read(Given))
     || Given <- [[{api_key, ?KEY}], none, ?KEY, fun() -> none end]
    ].

%% The start

warns_of_a_key_without_encryption_and_of_facts_for_the_cloud_test_() ->
    Http = ~"The API URL uses http, so the API key is sent without encryption",
    Facts = <<
        "Facts go through the PDP, and the cloud PDP does not serve them. ",
        "Use the URL of a PDP container"
    >>,
    Cloud = ~"https://cloudpdp.api.permit.io",
    with_ssl_(fun() ->
        [
            {Title, fun() ->
                {Settings, _, _} = read(Options),
                ?assertEqual(Expected, permitio_config:warnings(Settings))
            end}
         || {Title, Options, Expected} <- [
                {"defaults", #{}, []},
                {"https", #{api_url => ~"https://api.example.com"}, []},
                {"http", #{api_url => ~"http://api.example.com"}, [Http]},
                {"http on this machine", #{api_url => ~"http://127.0.0.1:1"}, []},
                {"http to a PDP", #{pdp_url => ~"http://pdp"}, []},
                {"facts for a container", #{facts_via_pdp => true}, []},
                {"checks of the cloud PDP", #{pdp_url => Cloud}, []},
                {"facts for the cloud PDP", #{pdp_url => Cloud, facts_via_pdp => true}, [Facts]},
                {"both",
                    #{
                        api_url => ~"http://api.example.com",
                        pdp_url => Cloud,
                        facts_via_pdp => true
                    },
                    [Http, Facts]}
            ]
        ]
    end).

has_the_version_of_the_application_test() ->
    _ = application:load(permitio),
    {ok, Version} = application:get_key(permitio, vsn),
    ?assertEqual(list_to_binary(Version), permitio_config:version()).

%% Helpers

%% The API is on this machine, so that a test needs no TLS.
read(Options) ->
    permitio_config:read(maps:merge(#{api_key => ?KEY, api_url => ~"http://localhost:1"}, Options)).

%% The text of the refusal. It never shows a value of the caller.
refused(Options) ->
    try read(Options) of
        Read -> error({was_accepted, Read})
    catch
        throw:{invalid_argument, Text} ->
            ?assertEqual(nomatch, binary:match(Text, [~"FAK", ~"secret", ~"permit.io"])),
            Text
    end.

wrong_url(Name) ->
    <<Name/binary, " must be a URL such as https://permit.example.com, without a user, a query or ",
        "a fragment">>.

without_variables(Fun) ->
    with_variables(#{}, Fun).

%% Only these variables of the SDK are set while Fun runs.
with_variables(Variables, Fun) ->
    Names = ["PERMIT_API_KEY", "PERMIT_API_URL", "PERMIT_PDP_URL"],
    Before = [{Name, os:getenv(Name)} || Name <- Names],
    Set = fun
        (Name, false) -> os:unsetenv(Name);
        (Name, Value) -> os:putenv(Name, Value)
    end,
    try
        [Set(Name, maps:get(Name, Variables, false)) || Name <- Names],
        Fun()
    after
        [Set(Name, Value) || {Name, Value} <- Before]
    end.

with_ssl(Fun) ->
    {ok, _} = application:ensure_all_started(ssl),
    Fun().

with_ssl_(Tests) ->
    {setup, fun() -> {ok, _} = application:ensure_all_started(ssl) end, Tests()}.

certificate(Name) ->
    #{cert := Der} = public_key:pkix_test_root_cert(Name, [
        {digest, sha256}, {key, {namedCurve, secp256r1}}
    ]),
    Der.

pem(Certificates) ->
    public_key:pem_encode([{'Certificate', Der, not_encrypted} || Der <- Certificates]).

with_file(Content, Fun) ->
    Name = "permitio-test-" ++ integer_to_list(erlang:unique_integer([positive])) ++ ".pem",
    File = filename:join(filename:basedir(user_cache, "permitio-tests"), Name),
    ok = filelib:ensure_dir(File),
    ok = file:write_file(File, Content),
    try
        Fun(File)
    after
        ok = file:delete(File)
    end.
