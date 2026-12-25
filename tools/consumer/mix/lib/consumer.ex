defmodule Consumer do
  @moduledoc "Uses the package permitio as an application does that has it from Hex."

  @doc "Makes one call and prints the result. The API key and the URLs come from the environment."
  def main(call) do
    {:ok, permit} = :permitio.start_link(%{scope: %{project: "p", environment: "e"}})
    call(call, permit)
    :permitio.stop(permit)
  end

  defp call("check", permit) do
    {:ok, allowed?} = :permitio.check(permit, "john", "read", "document:budget")
    IO.puts("john may read the budget: #{allowed?}")
  end

  defp call("sync", permit) do
    {:ok, %{user: user, created: new?}} =
      :permitio_users.sync(permit, %{key: "item-1", email: "ann@example.com"})

    # Personal data in a reply is a function, so that no print shows it by accident.
    IO.puts("#{user.email.()} is new: #{new?}")
  end

  defp call("list", permit) do
    {:ok, %{items: users}} = :permitio_users.list(permit)
    for user <- users, do: IO.puts("the address of #{user.key}: #{shown(user.email)}")
  end

  # A field without a value is the atom :null, and not nil.
  defp shown(:null), do: "none"
  defp shown(email), do: email.()
end
