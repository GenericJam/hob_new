defmodule HobNew.GeneratedProjectTest do
  use ExUnit.Case, async: false

  alias HobNew.Name
  alias HobNew.Project

  # Needs a checkout of hob with Hob.Storage in it, and compiles SQLite:
  #
  #     HOB_PATH=/path/to/hob mix test --include generated
  @moduletag :generated
  @moduletag timeout: :timer.minutes(15)

  # Not ExUnit's :tmp_dir, which is inside this checkout: Credo also reads the
  # .credo.exs of every folder above a project, so ours would decide.
  setup do
    tmp =
      Path.join(
        System.tmp_dir!(),
        "hob_new_#{System.unique_integer([:positive])}_#{System.pid()}"
      )

    File.mkdir_p!(tmp)
    on_exit(fn -> File.rm_rf!(tmp) end)

    hob = System.get_env("HOB_PATH") || flunk("set HOB_PATH to a checkout of hob")
    {:ok, name} = Name.parse("my_notes")
    folder = Path.join(tmp, "my_notes")
    :ok = name |> Project.files(path: Path.expand(hob)) |> Project.write!(folder)
    mix!(folder, ["deps.get"])
    %{folder: folder, data: Path.join(tmp, "data")}
  end

  test "passes its own checks, and two copies started at once share one database",
       %{folder: folder, data: data} do
    assert mix!(folder, ["ci"], [{"HOB_DATA_DIR", data}]) =~ "1 property, 2 tests"
    refute File.exists?(data), "tests touched the folder an installed app uses"

    prod = [{"MIX_ENV", "prod"}, {"HOB_DATA_DIR", data}]
    mix!(folder, ["compile"], prod)

    logs =
      ["one", "two"]
      |> Enum.map(fn body ->
        add = "{:ok, _} = MyNotes.Note.add(#{inspect(body)})"
        Task.async(fn -> mix!(folder, ["run", "-e", add], prod) end)
      end)
      |> Task.await_many(:infinity)

    refute Enum.join(logs) =~ "INSERT INTO", "an installed app would log what people write"

    kept =
      mix!(
        folder,
        ["run", "-e", "IO.inspect(Enum.sort(for n <- MyNotes.Note.all(), do: n.body))"],
        prod
      )

    assert kept =~ ~s(["one", "two"])
    assert File.regular?(Path.join(data, "app.db"))
  end

  defp mix!(folder, args, env \\ []) do
    {output, status} =
      System.cmd("mix", args, cd: folder, stderr_to_stdout: true, env: [{"MIX_ENV", nil} | env])

    assert status == 0, "mix #{Enum.join(args, " ")} failed:\n#{output}"
    output
  end
end
