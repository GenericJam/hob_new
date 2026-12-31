defmodule Mix.Tasks.Hob.New do
  @shortdoc "Makes a new desktop app with hob"

  @moduledoc """
  Makes a new desktop app in Elixir, drawn with [hob](https://github.com/GenericJam/hob).

      mix hob.new NAME

  This makes the folder NAME in the current one. NAME is also the name of the app, in
  lowercase letters, digits and underscores:

      mix hob.new my_notes

  gives the application `:my_notes`, the module `MyNotes` and a window called "My Notes".
  A folder that has something in it is left alone.

  It then offers to fetch the packages the app needs. Say no if you are offline, and run
  `mix deps.get` in the folder later. Where nobody can answer, as in a script, it doesn't
  fetch them.

  The new app opens a window that keeps notes in a database, has tests, and can be made into
  a package that people install. Its `README.md` says how, and its `AGENTS.md` tells coding
  agents how the project works.

  There are no options.
  """

  use Mix.Task

  alias HobNew.Name
  alias HobNew.Project

  @impl Mix.Task
  def run([name]) do
    # An option is no name either, and "--help" deserves better than the rules for names.
    if String.starts_with?(name, "-"), do: usage()

    with {:ok, name} <- Name.parse(name),
         :ok <- name |> Project.files() |> Project.write(name.app) do
      Mix.shell().info("Made #{name.title} in the folder #{name.app}.")
      next_steps(name, fetch?() and fetched?(name.app))
    else
      {:error, reason} -> Mix.raise("No app was made: #{reason}")
    end
  end

  def run(_args), do: usage()

  @spec usage() :: no_return()
  defp usage do
    Mix.raise(
      "Usage: mix hob.new NAME, such as: mix hob.new my_notes\n\nmix help hob.new has more."
    )
  end

  defp fetch?, do: Mix.shell().yes?("\nFetch the packages it needs now?")

  # Nobody can answer the other mix's questions, so it gets Hex without asking.
  defp fetched?(folder) do
    mix = System.find_executable("mix") || Mix.raise("There is no mix in the PATH.")
    args = ~w(do local.hex --force --if-missing + deps.get)

    case System.cmd(mix, args, cd: folder, into: IO.stream()) do
      {_output, 0} ->
        true

      {_output, _status} ->
        Mix.shell().error("\nThe packages couldn't be fetched. The app is made all the same.")
        false
    end
  end

  defp next_steps(name, fetched?) do
    Mix.shell().info("""

    Next:

        cd #{name.app}#{if fetched?, do: "", else: "\n    mix deps.get"}
        mix run --no-halt    # open the window

    The first run compiles everything, which takes a minute or two. README.md says how to
    test the app, and how to make a package that people can install.
    """)
  end
end
