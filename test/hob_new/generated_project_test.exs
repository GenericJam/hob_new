defmodule HobNew.GeneratedProjectTest do
  use ExUnit.Case, async: false

  alias HobNew.Name
  alias HobNew.Project

  # Fetches hob and compiles a whole project, so it isn't part of `mix ci`:
  #
  #     mix test --include generated
  #     HOB_CHECKOUT=/path/to/hob mix test --include generated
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

    {:ok, name} = Name.parse("my_notes")
    folder = Path.join(tmp, "my_notes")

    files =
      case System.get_env("HOB_CHECKOUT") do
        nil -> Project.files(name)
        checkout -> Project.files(name, path: Path.expand("apps/hob", checkout))
      end

    :ok = Project.write!(files, folder)
    mix!(folder, ["deps.get"])
    %{folder: folder, home: Path.join(tmp, "home")}
  end

  test "passes its own checks, and keeps development apart from two installed copies",
       %{folder: folder, home: home} do
    # Where an installed app would look, on Linux.
    installed = Path.join(home, "my_notes")
    env = [{"XDG_DATA_HOME", home}, {"HOB_HOME", nil}]

    assert mix!(folder, ["ci"], env) =~ "1 property, 2 tests"
    assert File.regular?(Path.join(folder, "tmp/test/my_notes/data/app.db"))
    refute File.exists?(installed), "tests touched the folder an installed app uses"

    # An app can't have the name of anything it depends on, hob's dependencies included.
    packages = File.ls!(Path.join(folder, "_build/test/lib")) -- ["my_notes"]
    assert "ecto" in packages
    assert for(name <- packages, match?({:ok, _name}, Name.parse(name)), do: name) == []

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

    # With a node name, the second one would stop at once.
    apps = for _copy <- 1..2, do: start_release!(folder, env)
    refute_receive {_port, {:exit_status, _status}}, 5000

    for {port, pid} <- apps do
      {_output, 0} = System.cmd("kill", ["-TERM", "#{pid}"])
      assert_receive {^port, {:exit_status, _status}}, 30_000
    end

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
        choice = problem.choices |> hd() |> elem(0)

        # A double click: neither goes on while the other could be at work, for which
        # this holds the lock. And a click on a window that is still open afterwards.
        lock = {MyNotes.Application, self()}
        true = :global.set_lock(lock)
        solve = fn -> MyNotes.Application.solve(problem, choice) end
        clicks = [Task.async(solve), Task.async(solve)]
        [nil, nil] = Enum.map(clicks, &Task.yield(&1, 3000))
        true = :global.del_lock(lock)
        [:ok, :ok] = Task.await_many(clicks, :infinity)
        :ok = MyNotes.Application.solve(problem, choice)
        IO.inspect({problem.kind, MyNotes.Note.all()})
        """,
        env
      )

    assert output =~ "[error]"
    assert output =~ "{:damaged, []}"
    refute output =~ "a second time"
  end

  defp add(body), do: "{:ok, _} = MyNotes.Note.add(#{inspect(body)})"

  defp release!(folder, code, env) do
    code =
      "{:ok, _} = Application.ensure_all_started(:my_notes)\n#{code}\nApplication.stop(:my_notes)"

    run!(program(folder), ["eval", code], folder, env)
  end

  defp start_release!(folder, env) do
    port =
      Port.open({:spawn_executable, program(folder)}, [
        :binary,
        :exit_status,
        :stderr_to_stdout,
        args: ["start"],
        env:
          for({name, value} <- env, do: {~c"#{name}", if(value, do: ~c"#{value}", else: false)})
      ])

    {:os_pid, pid} = Port.info(port, :os_pid)
    on_exit(fn -> System.cmd("kill", ["-KILL", "#{pid}"], stderr_to_stdout: true) end)
    {port, pid}
  end

  defp program(folder), do: Path.join(folder, "_build/prod/rel/my_notes/bin/my_notes")

  defp mix!(folder, args, env \\ []), do: run!("mix", args, folder, [{"MIX_ENV", nil} | env])

  defp run!(command, args, folder, env) do
    {output, status} = System.cmd(command, args, cd: folder, stderr_to_stdout: true, env: env)
    assert status == 0, "#{command} #{Enum.join(args, " ")} failed:\n#{output}"
    output
  end
end
