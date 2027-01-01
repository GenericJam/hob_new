defmodule HobNew.Project do
  @moduledoc """
  The files of a new project.

  `files/2` works them out in memory and `write/2` puts them on disk, so a test
  can look at a project without making one.

  The templates are compiled into this module, because an installed archive has
  no checkout to read them from.
  """

  alias HobNew.Name

  # Read while compiling, before there is an application folder to ask for.
  # credo:disable-for-next-line ExSlop.Check.Warning.PathExpandPriv
  @templates Path.expand("../../priv/templates/hob.new", __DIR__)

  # {file in the templates folder, path in the project}. `app_name` in a path becomes
  # the app's name.
  # The templates have no leading dot, because Hex leaves dotfiles out.
  @files [
    {"agents.md.eex", "AGENTS.md"},
    {"claude.md", "CLAUDE.md"},
    {"readme.md.eex", "README.md"},
    {"credo.exs", ".credo.exs"},
    {"formatter.exs", ".formatter.exs"},
    {"gitattributes", ".gitattributes"},
    {"gitignore", ".gitignore"},
    {"tool-versions", ".tool-versions"},
    {"mix.exs.eex", "mix.exs"},
    {"hob.exs", "hob.exs"},
    {"config.exs.eex", "config/config.exs"},
    {"application.ex.eex", "lib/app_name/application.ex"},
    {"identity.ex.eex", "lib/app_name/identity.ex"},
    {"note.ex.eex", "lib/app_name/note.ex"},
    {"repo.ex.eex", "lib/app_name/repo.ex"},
    {"window.ex.eex", "lib/app_name/window.ex"},
    {"problem_window.ex.eex", "lib/app_name/problem_window.ex"},
    {"icon.png", "priv/branding/icon.png"},
    {"migrations_formatter.exs", "priv/repo/migrations/.formatter.exs"},
    {"create_notes.exs.eex", "priv/repo/migrations/20260101000000_create_notes.exs"},
    {"env.sh", "rel/env.sh.eex"},
    {"env.bat", "rel/env.bat.eex"},
    {"note_test.exs.eex", "test/app_name/note_test.exs"},
    {"window_test.exs.eex", "test/app_name/window_test.exs"},
    {"problem_window_test.exs.eex", "test/app_name/problem_window_test.exs"},
    {"data_case.ex.eex", "test/support/data_case.ex"},
    {"test_helper.exs.eex", "test/test_helper.exs"}
  ]

  # The one place that says which hob from Hex a new project gets ("~> 0.1" wouldn't find a
  # release candidate). No release there has the `Hob.Window` that the templates use, so a
  # project made without a checkout of hob doesn't work yet. The next release will have it and
  # fits this requirement too. Then name that release here, and have CI take hob from Hex again:
  # `.github/workflows/test.yml` checks out a commit of hob until then.
  @hob_version "~> 0.1.0-rc.1"
  @hob_packages [:hob, :hob_native, :hob_components]

  @doc """
  The project's files as `{path, content}`, with paths relative to its folder.

  The project gets hob from Hex or, for work on hob itself, from the checkout of its
  repository at `hob_checkout`. That one builds the native library with Rust.
  """
  @spec files(Name.t(), Path.t() | nil) :: [{Path.t(), binary()}]
  def files(%Name{} = name, hob_checkout \\ nil) do
    assigns = [
      app: name.app,
      module: name.module,
      title: name.title,
      id: id(name),
      hob: for(package <- @hob_packages, do: {package, source(package, hob_checkout)}),
      # The folder that has hob's packages, whose guides AGENTS.md names.
      hob_apps: if(hob_checkout, do: apps_folder(hob_checkout), else: "deps")
    ]

    for {template, path} <- @files do
      path = String.replace(path, "app_name", name.app)
      {path, template |> render(assigns) |> format(path)}
    end
  end

  # example.com belongs to nobody, so the id is valid and can't be somebody else's.
  defp id(name) do
    "com.example." <> (name.app |> String.split("_", trim: true) |> Enum.join("-"))
  end

  defp source(_package, nil), do: inspect(@hob_version)

  # hob_dev names hob too, by its version.
  defp source(package, checkout) do
    path = Path.join(apps_folder(checkout), Atom.to_string(package))
    "path: #{inspect(path)}, override: true"
  end

  defp apps_folder(checkout), do: Path.join(Path.expand(checkout), "apps")

  @doc """
  Writes `files` into `folder`, which must not exist or be empty.

  Checking first means a mistyped name can't overwrite someone's work. The error is a
  sentence to show to the person who typed it.
  """
  @spec write([{Path.t(), binary()}], Path.t()) :: :ok | {:error, String.t()}
  def write(files, folder) do
    case File.ls(folder) do
      {:ok, []} ->
        write_all(files, folder)

      {:error, :enoent} ->
        write_all(files, folder)

      {:ok, _names} ->
        {:error, "the folder #{folder} isn't empty; choose another name, or empty it first"}

      {:error, reason} ->
        {:error, "#{folder} can't be the project's folder: #{:file.format_error(reason)}"}
    end
  end

  defp write_all(files, folder) do
    case Enum.find_value(files, &problem(&1, folder)) do
      nil -> :ok
      problem -> {:error, problem <> incomplete(folder)}
    end
  end

  # Writes one file, and says what went wrong, if anything did.
  defp problem({path, content}, folder) do
    file = Path.join(folder, path)
    parent = Path.dirname(file)

    with {_parent, :ok} <- {parent, File.mkdir_p(parent)},
         {_file, :ok} <- {file, File.write(file, content)} do
      nil
    else
      {path, {:error, reason}} -> "#{path} can't be made: #{:file.format_error(reason)}"
    end
  end

  defp incomplete(folder) do
    case File.ls(folder) do
      {:ok, [_ | _]} -> "; the folder #{folder} is there, but incomplete, and can be deleted"
      _nothing_made -> ""
    end
  end

  # What the generated .formatter.exs imports from ecto, ecto_sql and stream_data,
  # as far as the templates use it. The generated project's format check notices
  # one that is missing.
  @without_parens [add: 3, all: :*, check: 2, create: 2, field: 2, from: 2, property: 2]

  # The length of the app's name decides where lines break, so no template can be
  # laid out right for every name.
  defp format(content, path) do
    if Path.extname(path) in [".ex", ".exs"] do
      # Twice: a call that is too long for its line only because of the app's name can come out
      # of the first round in a way that the formatter itself would change.
      content |> format_once(path) |> format_once(path)
    else
      content
    end
  end

  defp format_once(content, path) do
    formatted = Code.format_string!(content, file: path, locals_without_parens: @without_parens)
    IO.iodata_to_binary([formatted, ?\n])
  end

  for {template, _path} <- @files do
    file = Path.join(@templates, template)
    @external_resource file

    if Path.extname(template) == ".eex" do
      defp render(unquote(template), var!(assigns)),
        do: unquote(EEx.compile_file(file))
    else
      defp render(unquote(template), _assigns), do: unquote(File.read!(file))
    end
  end
end
