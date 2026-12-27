#!/usr/bin/env escript
%% -*- erlang -*-
%% Prints the Hex packages of this repository in the format CycloneDX, for a scan of advisories:
%% those of rebar.lock, and the plugins of rebar3 with all that they need. rebar3 fetches the
%% plugins before any command and does not lock them, so run one of its commands first:
%%
%%     rebar3 plugins list
%%     escript tools/dev_packages.escript _build/default/plugins
-mode(compile).

main([Folder]) ->
    Installed = [installed(File) || File <- filelib:wildcard(Folder ++ "/*/hex_metadata.config")],
    case pinned() -- Installed of
        [] ->
            Components = [component(Package) || Package <- lists:usort(locked() ++ Installed)],
            io:put_chars([
                json:encode(#{
                    bomFormat => ~"CycloneDX",
                    specVersion => ~"1.6",
                    version => 1,
                    components => Components
                }),
                $\n
            ]);
        [{Name, Version} | _] ->
            fail([Folder, " has no ", Name, " ", Version, ". Run `rebar3 plugins list` first."])
    end;
main(_) ->
    fail("Usage: escript tools/dev_packages.escript <folder of the plugins>").

fail(Text) ->
    ok = file:write(standard_error, [Text, "\n"]),
    halt(1).

component({Name, Version}) ->
    #{
        type => library,
        name => Name,
        version => Version,
        purl => <<"pkg:hex/", Name/binary, "@", Version/binary>>
    }.

%% The metadata that Hex put into a package.
installed(File) ->
    {ok, Metadata} = file:consult(File),
    {proplists:get_value(~"name", Metadata), proplists:get_value(~"version", Metadata)}.

pinned() ->
    {ok, Config} = file:consult("rebar.config"),
    [
        pinned(Plugin)
     || Key <- [plugins, project_plugins], Plugin <- proplists:get_value(Key, Config, [])
    ].

pinned({Name, Version}) when is_list(Version) ->
    {atom_to_binary(Name), list_to_binary(Version)};
pinned({Name, _}) ->
    pinned(Name);
pinned(Name) ->
    fail(["rebar.config does not pin the plugin ", atom_to_list(Name), " to a version of Hex."]).

locked() ->
    case file:consult("rebar.lock") of
        {ok, [[]]} -> [];
        {ok, [{_, Packages} | _]} -> [locked(Package) || Package <- Packages]
    end.

locked({_, {pkg, Name, Version}, _}) ->
    {Name, Version};
locked(Package) ->
    fail(["rebar.lock has ", element(1, Package), ", which is not from Hex."]).
