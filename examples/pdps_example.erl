-module(pdps_example).
-moduledoc "Lists the PDPs of the environment, and tells them to read all their data again.".

-export([run/1]).

-spec run(permitio:client()) -> ok.
run(Permit) ->
    {ok, Pdps} = permitio_pages:to_list(permitio_pdps:all(Permit)),
    [io:format("found the PDP ~ts, ~p~n", [Id, Name]) || #{id := Id, name := Name} <- Pdps],

    %% Returns at once. The PDPs read their data after that, and their logs show the reason.
    Request = #{reason => ~"The staff list changed"},
    {ok, #{pdp_ids := Told}} = permitio_pdps:refresh(Permit, Request),
    io:format("told ~b PDPs to read their data again~n", [length(Told)]),

    {ok, #{items := [#{id := First} | _]}} = permitio_pdps:list(Permit, #{per_page => 1}),
    {ok, #{update_id := UpdateId}} = permitio_pdps:refresh_pdp(Permit, First, Request),
    io:format("the refresh of ~ts has the ID ~ts~n", [First, UpdateId]).
