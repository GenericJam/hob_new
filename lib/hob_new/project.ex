defmodule HobNew.Project do
  @moduledoc """
  The files of a new project.

  `files/2` works them out in memory and `write!/2` puts them on disk, so a test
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
    {"config.exs.eex", "config/config.exs"},
    {"application.ex.eex", "lib/app_name/application.ex"},
    {"note.ex.eex", "lib/app_name/note.ex"},
    {"repo.ex.eex", "lib/app_name/repo.ex"},
    {"migrations_formatter.exs", "priv/repo/migrations/.formatter.exs"},
    {"create_notes.exs.eex", "priv/repo/migrations/20260101000000_create_notes.exs"},
    {"env.sh", "rel/env.sh.eex"},
    {"env.bat", "rel/env.bat.eex"},
    {"note_test.exs.eex", "test/app_name/note_test.exs"},
    {"data_case.ex.eex", "test/support/data_case.ex"},
    {"test_helper.exs.eex", "test/test_helper.exs"}
  ]

  # hob isn't on Hex yet. A commit and not a branch, so that a project made today
  # and one made tomorrow by the same archive are the same.
  @hob [
    git: "https://github.com/GenericJam/hob.git",
    ref: "1ad14303aaf75efe88ddb62908d74dac81fb4163",
    sparse: "apps/hob"
  ]

  @typedoc "Where the project gets hob from: the options of a Mix dependency, such as `[path: \"../hob/apps/hob\"]`."
  @type hob_source :: keyword()

  @doc """
  The project's files as `{path, content}`, with paths relative to its folder.

  Without `hob_source` it gets hob from the commit this version was tried with.
  """
  @spec files(Name.t(), hob_source()) :: [{Path.t(), String.t()}]
  def files(%Name{} = name, hob_source \\ @hob) do
    assigns = [app: name.app, module: name.module, title: name.title, hob_source: hob_source]

    for {template, path} <- @files do
      path = String.replace(path, "app_name", name.app)
      {path, template |> render(assigns) |> format(path)}
    end
  end

  @doc """
  Writes `files` into `folder`, which must not exist or be empty.

  Checking first means a mistyped path can't overwrite someone's work.
  """
  @spec write!([{Path.t(), String.t()}], Path.t()) :: :ok
  def write!(files, folder) do
    case File.ls(folder) do
      {:ok, [_ | _]} ->
        raise File.Error, reason: :eexist, action: "make a project in", path: folder

      {:ok, []} ->
        :ok

      {:error, :enoent} ->
        :ok

      {:error, reason} ->
        raise File.Error, reason: reason, action: "make a project in", path: folder
    end

    for {path, content} <- files do
      target = Path.join(folder, path)
      File.mkdir_p!(Path.dirname(target))
      File.write!(target, content)
    end

    :ok
  end

  # What the generated .formatter.exs imports from ecto, ecto_sql and stream_data,
  # as far as the templates use it. The generated project's format check notices
  # one that is missing.
  @without_parens [add: 3, all: :*, check: 2, create: 2, field: 2, from: 2, property: 2]

  # The length of the app's name decides where lines break, so no template can be
  # laid out right for every name.
  defp format(content, path) do
    if Path.extname(path) in [".ex", ".exs"] do
      formatted = Code.format_string!(content, file: path, locals_without_parens: @without_parens)
      IO.iodata_to_binary([formatted, ?\n])
    else
      content
    end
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
