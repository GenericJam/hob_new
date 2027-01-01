defmodule HobNew.ProjectTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias HobNew.Name
  alias HobNew.Project

  @moduletag :tmp_dir

  defp files(app) do
    {:ok, name} = Name.parse(app)
    Project.files(name)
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
  end

  test "code with a long app name is as the formatter leaves it" do
    app = String.duplicate("long_app", 8)

    for file <- ~w(application identity problem_window repo window) do
      code = Map.new(files(app))["lib/#{app}/#{file}.ex"]
      assert IO.iodata_to_binary([Code.format_string!(code), ?\n]) == code
    end
  end

  test "hob comes from Hex, or from a checkout of its repository" do
    {:ok, name} = Name.parse("my_notes")

    assert Map.new(Project.files(name))["mix.exs"] =~ ~s({:hob_native, "~> 0.1.0-rc.1"})

    assert Map.new(Project.files(name, "/src/hob"))["mix.exs"] =~
             ~s({:hob_native, path: "/src/hob/apps/hob_native", override: true})
  end

  test "AGENTS.md says where the guides of that hob are" do
    {:ok, name} = Name.parse("my_notes")

    assert Map.new(Project.files(name))["AGENTS.md"] =~ "`deps/hob/guides/ui/events.md`"

    assert Map.new(Project.files(name, "/src/hob"))["AGENTS.md"] =~
             "`/src/hob/apps/hob/guides/ui/events.md`"
  end

  # As hob checks it, and Apple, who takes no underscore.
  property "every accepted name gives an app identity that is valid on every system" do
    check all(app <- app_names()) do
      identity = Map.new(files(app))["lib/#{app}/identity.ex"]
      assert [_all, id] = Regex.run(~r/new!\(\s*id: "([^"]+)"/, identity)
      assert id =~ ~r/\Acom\.example\.[a-z][a-z0-9]*(-[a-z0-9]+)*\z/
    end
  end

  test "the icon is a square PNG of the size hob recommends" do
    assert <<0x89, "PNG\r\n", 0x1A, "\n", _length::32, "IHDR", 1024::32, 1024::32, _rest::binary>> =
             Map.new(files("my_notes"))["priv/branding/icon.png"]
  end

  test "write/2 puts every file in a new folder", %{tmp_dir: tmp} do
    folder = Path.join(tmp, "my_notes")
    files = files("my_notes")

    assert Project.write(files, folder) == :ok
    for {path, content} <- files, do: assert(File.read!(Path.join(folder, path)) == content)
  end

  test "write/2 leaves a folder with something in it alone, and says so", %{tmp_dir: tmp} do
    File.write!(Path.join(tmp, "mix.exs"), "mine")

    assert {:error, reason} = Project.write(files("my_notes"), tmp)
    assert reason =~ "isn't empty; choose another name"
    assert File.ls!(tmp) == ["mix.exs"]
    assert File.read!(Path.join(tmp, "mix.exs")) == "mine"
  end

  test "write/2 leaves a file in the folder's place alone, and says so", %{tmp_dir: tmp} do
    file = Path.join(tmp, "my_notes")
    File.write!(file, "mine")

    assert {:error, reason} = Project.write(files("my_notes"), file)
    assert reason =~ "not a directory"
    assert File.read!(file) == "mine"
  end

  test "write/2 says so when it may not write", %{tmp_dir: tmp} do
    File.chmod!(tmp, 0o555)
    on_exit(fn -> File.chmod!(tmp, 0o755) end)

    assert {:error, reason} = Project.write(files("my_notes"), tmp)
    assert reason == "#{tmp}/AGENTS.md can't be made: permission denied"

    folder = Path.join(tmp, "my_notes")
    assert {:error, reason} = Project.write(files("my_notes"), folder)
    assert reason == "#{folder} can't be made: permission denied"

    assert File.ls!(tmp) == []
  end

  test "write/2 says that a project it couldn't finish is incomplete", %{tmp_dir: tmp} do
    folder = Path.join(tmp, "my_notes")
    files = [{"lib", "a file"}, {"lib/window.ex", "in a folder of that name"}]

    assert {:error, reason} = Project.write(files, folder)
    assert reason =~ "#{folder}/lib can't be made: "
    assert reason =~ "the folder #{folder} is there, but incomplete, and can be deleted"
    assert File.ls!(folder) == ["lib"]
  end
end
