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
    %{folder: folder, home: Path.join(tmp, "home")}
  end

  test "passes its own checks, and keeps development apart from two installed copies",
       %{folder: folder, home: home} do
    # Where an installed app would look, on Linux.
    installed = Path.join(home, "my_notes")
    hob_folders = ~w(HOB_HOME HOB_DATA_DIR HOB_CONFIG_DIR HOB_CACHE_DIR HOB_LOG_DIR)
    env = [{"XDG_DATA_HOME", home} | Enum.map(hob_folders, &{&1, nil})]

    assert mix!(folder, ["ci"], env) =~ "1 property, 2 tests"
    assert File.regular?(Path.join(folder, "tmp/test/my_notes/data/app.db"))
    refute File.exists?(installed), "tests touched the folder an installed app uses"

    mix!(folder, ["run", "-e", add("from development")], env)
    assert File.regular?(Path.join(folder, "tmp/dev/my_notes/data/app.db"))
    refute File.exists?(installed), "development touched the folder an installed app uses"

    mix!(folder, ["release"], [{"MIX_ENV", "prod"} | env])

    logs =
      ["one", "two"]
      |> Enum.map(fn body -> Task.async(fn -> release!(folder, add(body), env) end) end)
      |> Task.await_many(:infinity)
      |> Enum.join()

    refute logs =~ "INSERT INTO", "an installed app would log what people write"
    refute logs =~ "[error]", logs

    # Another copy of the app is writing, so the setting waits in memory. Only the
    # app's prep_stop/1 keeps it from being lost.
    release!(
      folder,
      """
      {:ok, other} = Exqlite.Sqlite3.open(MyNotes.Repo.config()[:database])
      :ok = Exqlite.Sqlite3.execute(other, "BEGIN IMMEDIATE")
      :ok = Hob.Settings.put(:theme, "dark")
      spawn(fn -> Process.sleep(1000); Exqlite.Sqlite3.execute(other, "COMMIT") end)
      """,
      env
    )

    assert release!(
             folder,
             """
             notes = Enum.sort(for note <- MyNotes.Note.all(), do: note.body)
             IO.inspect({notes, Hob.Settings.get(:theme)})
             IO.inspect(System.get_env("RELEASE_DISTRIBUTION"))
             """,
             env
           ) =~ ~s({["one", "two"], "dark"}\n"none")

    database = Path.join(installed, "app.db")
    for file <- Path.wildcard(database <> "*"), do: File.rm!(file)
    File.write!(database, String.duplicate("not a database ", 1000))

    # The app still opens, says what is wrong, and can be closed without an answer.
    unsolved = release!(folder, "false = Hob.Settings.loaded?()", env)
    assert unsolved =~ "[error]"
    refute unsolved =~ "settings weren't saved"

    # Or it goes on when that is solved.
    output =
      release!(
        folder,
        """
        nil = Process.whereis(MyNotes.Repo)
        {:error, problem} = Hob.Storage.migrate(MyNotes.Repo)
        :ok = MyNotes.Application.solve(problem, problem.choices |> hd() |> elem(0))
        IO.inspect({problem.kind, MyNotes.Note.all()})
        """,
        env
      )

    assert output =~ "[error]"
    assert output =~ "{:damaged, []}"
  end

  defp add(body), do: "{:ok, _} = MyNotes.Note.add(#{inspect(body)})"

  defp release!(folder, code, env) do
    code =
      "{:ok, _} = Application.ensure_all_started(:my_notes)\n#{code}\nApplication.stop(:my_notes)"

    run!(Path.join(folder, "_build/prod/rel/my_notes/bin/my_notes"), ["eval", code], folder, env)
  end

  defp mix!(folder, args, env \\ []), do: run!("mix", args, folder, [{"MIX_ENV", nil} | env])

  defp run!(command, args, folder, env) do
    {output, status} = System.cmd(command, args, cd: folder, stderr_to_stdout: true, env: env)
    assert status == 0, "#{command} #{Enum.join(args, " ")} failed:\n#{output}"
    output
  end
end
