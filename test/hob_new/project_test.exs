defmodule HobNew.ProjectTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias HobNew.Name
  alias HobNew.Project

  @moduletag :tmp_dir

  defp files(app) do
    {:ok, name} = Name.parse(app)
    Project.files(name, path: "../hob")
  end

  defp app_names do
    gen all(
          head <- string(?a..?z, length: 1),
          tail <- string([?a..?z, ?0..?9, ?_], max_length: 63),
          match?({:ok, _name}, Name.parse(head <> tail))
        ) do
      head <> tail
    end
  end

  property "every accepted name gives Elixir files that parse, with paths inside the project" do
    check all(app <- app_names()) do
      for {path, content} <- files(app) do
        assert {:ok, ^path} = Path.safe_relative(path)
        refute app != "app_name" and path =~ "app_name"
        if Path.extname(path) in [".ex", ".exs"], do: Code.string_to_quoted!(content)
      end
    end
  end

  test "the app's name is in the paths and its module in the code" do
    files = Map.new(files("my_notes"))

    assert files["lib/my_notes/repo.ex"] =~ "defmodule MyNotes.Repo do"
    assert files["mix.exs"] =~ "app: :my_notes"
    assert files["mix.exs"] =~ ~s({:hob, [path: "../hob"]})
  end

  test "write!/2 puts every file in a new folder", %{tmp_dir: tmp} do
    folder = Path.join(tmp, "my_notes")
    files = files("my_notes")

    assert Project.write!(files, folder) == :ok
    for {path, content} <- files, do: assert(File.read!(Path.join(folder, path)) == content)
  end

  test "write!/2 leaves a folder with something in it alone", %{tmp_dir: tmp} do
    File.write!(Path.join(tmp, "mix.exs"), "mine")

    assert_raise File.Error, ~r/make a project in/, fn ->
      Project.write!(files("my_notes"), tmp)
    end

    assert File.ls!(tmp) == ["mix.exs"]
    assert File.read!(Path.join(tmp, "mix.exs")) == "mine"
  end
end
