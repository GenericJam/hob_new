# An installed hob_new archive comes before this project's own modules, so `mix hob.new` in a
# checkout would run the installed version. In the checkout, the checkout's code wins.
for path <- :code.get_path(),
    path |> to_string() |> String.contains?("/archives/hob_new-"),
    do: Code.delete_path(to_string(path))

defmodule HobNew.MixProject do
  use Mix.Project

  @source_url "https://github.com/GenericJam/hob_new"

  def project do
    [
      app: :hob_new,
      version: "0.1.0-dev",
      elixir: "~> 1.20",
      deps: deps(),
      aliases: aliases(),
      description: "Project generator for hob, desktop apps in Elixir",
      source_url: @source_url,
      package: package(),
      docs: docs()
    ]
  end

  # The compiled templates call EEx when they run. It comes with Elixir.
  def application, do: [extra_applications: [:eex]]

  def cli, do: [preferred_envs: [ci: :test]]

  defp aliases do
    [
      setup: ["deps.get", "cmd git config core.hooksPath .githooks"],
      ci: [
        "compile --warnings-as-errors",
        "format --check-formatted",
        "credo --strict",
        "ex_dna --max-clones 0",
        "test"
      ]
    ]
  end

  # Development and test only. hob_new ships as a Mix archive, which holds this
  # project's own modules and none of its dependencies, so a runtime dependency
  # would be missing on every machine that installs it.
  defp deps do
    [
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:ex_slop, "~> 0.4", only: [:dev, :test], runtime: false},
      {:jump_credo_checks, "~> 0.1.0", only: [:dev, :test], runtime: false},
      {:ex_dna, "~> 1.5", only: [:dev, :test], runtime: false},
      {:reach, "~> 2.7", only: [:dev, :test], runtime: false},
      # Run it as `mix do app.start + deps.audit`: on its own, mix_audit doesn't
      # start the YAML parser it needs.
      {:mix_audit, "~> 2.1", only: [:dev, :test], runtime: false},
      {:stream_data, "~> 1.4", only: [:dev, :test]},
      {:ex_doc, "~> 0.40", only: :dev, runtime: false}
    ]
  end

  defp docs do
    [
      main: "readme",
      source_url_pattern: "#{@source_url}/blob/main/%{path}#L%{line}",
      extras: [
        "README.md": [title: "hob_new"],
        "CHANGELOG.md": [title: "Changelog"]
      ]
    ]
  end

  defp package do
    [
      licenses: ["MIT"],
      links: %{"GitHub" => @source_url}
    ]
  end
end
