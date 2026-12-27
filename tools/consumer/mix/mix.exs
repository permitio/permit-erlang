defmodule Consumer.MixProject do
  use Mix.Project

  def project do
    [
      app: :consumer,
      version: "0.1.0",
      elixir: "~> 1.18",
      deps: [{:permitio, "~> 1.0"}]
    ]
  end
end
