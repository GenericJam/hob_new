defmodule HobNew.GeneratedProjectTest do
  use ExUnit.Case, async: false

  alias HobNew.Name
  alias HobNew.Project

  # Fetches packages and compiles whole projects, so it isn't part of `mix ci`:
  #
  #     mix test --include generated
  #     mix test --include display       # also packages the app and opens its window
  #
  # With HOB_CHECKOUT=/path/to/hob the project gets hob from there. Its native library is
  # then built with Rust. Until a release on Hex has Hob.Window, the tests pass only that way.
  @moduletag timeout: :timer.minutes(90)

  # Windows without a screen: never on the one of the person who runs this.
  @no_screen [{"HOB_HEADLESS", "1"}, {"DISPLAY", nil}, {"WAYLAND_DISPLAY", nil}]

  # Not ExUnit's :tmp_dir, which is inside this checkout: Credo also reads the
  # .credo.exs of every folder above a project, so ours would decide.
  setup_all do
    tmp =
      Path.join(
        System.tmp_dir!(),
        "hob_new_#{System.unique_integer([:positive])}_#{System.pid()}"
      )

    File.mkdir_p!(tmp)
    on_exit(fn -> File.rm_rf!(tmp) end)

    folder = Path.join(tmp, "my_notes")

    case System.get_env("HOB_CHECKOUT") do
      nil ->
        assert install_and_run!(tmp, "y") =~ "cd my_notes\n    mix run --no-halt"

      checkout ->
        # One that isn't there must not look like a fault of the project.
        assert File.regular?(Path.join(checkout, "apps/hob/mix.exs")),
               "HOB_CHECKOUT=#{checkout} is no checkout of hob"

        assert install_and_run!(tmp, "n") =~ "cd my_notes\n    mix deps.get\n"
        # The files that say where hob is.
        for {path, content} <- files("my_notes", checkout),
            path in ["AGENTS.md", "mix.exs"],
            do: File.write!(Path.join(folder, path), content)

        mix!(folder, ["deps.get"])
    end

    %{tmp: tmp, folder: folder, home: Path.join(tmp, "home")}
  end

  # As somebody who installs hob_new does it: from the archive, outside the checkout. `answer`
  # is for the question about the packages.
  defp install_and_run!(tmp, answer) do
    archive = Path.join(tmp, "hob_new.ez")
    env = [{"MIX_HOME", Path.join(tmp, "mix_home")}]

    run!("mix", ["archive.build", "-o", archive], File.cwd!(), [])
    run!("mix", ["archive.install", "--force", archive], tmp, env)
    output = run!("sh", ["-c", "echo #{answer} | mix hob.new my_notes"], tmp, env)

    assert output =~ "Made My Notes in the folder my_notes."
    output
  end

  @tag :generated
  test "passes its own checks, and keeps development apart from two installed copies",
       %{folder: folder, home: home} do
    # Where an installed app would look, on Linux.
    installed = Path.join(home, "my_notes")
    env = [{"XDG_DATA_HOME", home}, {"HOB_HOME", nil} | @no_screen]

    assert mix!(folder, ["ci"], env) =~ "1 property, 8 tests"
    assert File.regular?(Path.join(folder, "tmp/test/my_notes/data/app.db"))
    refute File.exists?(installed), "tests touched the folder an installed app uses"

    # The tests had no native library, so they need none.
    native = "IO.puts(Hob.Native.NIF.compiled?())"
    assert mix!(folder, ["run", "-e", native], [{"MIX_ENV", "test"} | env]) =~ "false"

    # What its AGENTS.md sends an agent to read.
    agents = File.read!(Path.join(folder, "AGENTS.md"))
    [hob] = Regex.run(~r/`(\S+\/hob)\/usage-rules\.md`/, agents, capture: :all_but_first)

    guides =
      for [name] <- Regex.scan(~r/`([a-z-]+\/[a-z-]+\.md)`/, agents, capture: :all_but_first),
          do: Path.join("guides", name)

    assert [_first, _second | _others] = guides

    for file <- ["usage-rules.md" | guides],
        do: assert(File.regular?(Path.expand(Path.join(hob, file), folder)), "hob has no #{file}")

    # Closing the window ends `mix run` too.
    mix!(folder, ["run", "--no-halt", "-e", add("from development") <> "\n" <> close(:main)], env)
    assert File.regular?(Path.join(folder, "tmp/dev/my_notes/data/app.db"))
    refute File.exists?(installed), "development touched the folder an installed app uses"

    # An app can't have the name of anything it depends on, hob's dependencies included, nor
    # give its modules the name of one of theirs.
    names =
      for lib <- Path.wildcard(Path.join(folder, "_build/{dev,test}/lib/*")),
          app = Path.basename(lib),
          app != "my_notes",
          name <- [app | module_names(lib)],
          uniq: true,
          do: name

    assert "ecto" in names
    assert "bandit" in names
    assert for(name <- names, match?({:ok, _name}, Name.parse(name)), do: name) == []

    make_release!(folder, env)

    logs =
      ["one", "two"]
      |> Enum.map(fn body -> Task.async(fn -> release!(folder, add(body), env) end) end)
      |> Task.await_many(:infinity)
      |> Enum.join()

    refute logs =~ "INSERT INTO", "an installed app would log what people write"
    refute logs =~ "[error]", logs

    # Another copy of the app is writing, so the setting waits in memory, and is saved as the
    # app ends.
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

    # Closing the window ends the app: it would go on for ever, with nothing to see.
    release!(folder, close(:main), env)

    # Another copy of the app is writing. If that takes longer than a write waits, the window says
    # so. And a window that is closed during a write closes after it.
    release!(
      folder,
      """
      {:ok, other} = Exqlite.Sqlite3.open(MyNotes.Repo.config()[:database])
      :ok = Exqlite.Sqlite3.execute(other, "BEGIN IMMEDIATE")

      add = fn ->
        window = Hob.Windows.whereis(MyNotes.Windows, :main)
        send(window, {:change, :draft, "kept"})
        send(window, {:submit, :add, "kept"})
      end

      add.()
      Process.sleep(7000)
      [%{status: :ok, assigns: assigns}] = Hob.Windows.list(MyNotes.Windows)
      %{draft: "kept", error: "That couldn't" <> _} = assigns

      add.()
      spawn(fn -> Hob.Windows.close(MyNotes.Windows, :main) end)
      Process.sleep(1000)
      :ok = Exqlite.Sqlite3.execute(other, "COMMIT")
      Process.sleep(60_000)
      raise "the app didn't end"
      """,
      env
    )

    bodies = "IO.inspect(for note <- MyNotes.Note.all(), do: note.body)"
    assert release!(folder, bodies, env) =~ ~s(["kept", )
  end

  @tag :generated
  test "a note that is kept isn't offered again when only reading fails",
       %{tmp: tmp, folder: folder} do
    env = [{"XDG_DATA_HOME", Path.join(tmp, "unread")}, {"HOB_HOME", nil} | @no_screen]
    make_release!(folder, env)

    # The table gets another name as soon as the note is in it, so reading it fails.
    output =
      release!(
        folder,
        """
        rename = fn
          _event, _times, %{query: "INSERT INTO " <> _}, _config ->
            MyNotes.Repo.query!("ALTER TABLE notes RENAME TO kept")

          _event, _times, _query, _config ->
            :ok
        end

        :ok = :telemetry.attach("rename", [:my_notes, :repo, :query], rename, nil)

        window = MyNotes.Windows.whereis(:main)
        for event <- [{:change, :draft, "once"}, {:submit, :add, "once"}, {:submit, :add, "once"}],
            do: send(window, event)

        [%{status: :ok, assigns: assigns}] = MyNotes.Windows.list(timeout: 5000)
        IO.inspect({assigns.draft, assigns.error, MyNotes.Repo.query!("SELECT body FROM kept").rows})
        """,
        env
      )

    assert output =~ ~s({"", "The notes can't be read now, so this list may be old.", [["once"]]})
  end

  @tag :generated
  test "goes on from damaged data, by what the person chooses", %{tmp: tmp, folder: folder} do
    home = Path.join(tmp, "damaged")
    installed = Path.join(home, "my_notes")
    env = [{"XDG_DATA_HOME", home}, {"HOB_HOME", nil} | @no_screen]
    make_release!(folder, env)
    damage!(installed)

    # The app still opens, says what is wrong, and can be closed without an answer.
    unsolved = release!(folder, "false = Hob.Settings.loaded?()", env)
    assert unsolved =~ "[error] Your data can't be read"
    refute unsolved =~ "settings weren't saved"
    release!(folder, close(:hob_storage_problem), env)

    # It goes on when that is solved, by a click in hob's window for the problem.
    output =
      release!(
        folder,
        """
        [%{name: :hob_storage_problem, pid: window, assigns: %{problem: problem}}] =
          Hob.Windows.list(MyNotes.Windows)

        nil = Process.whereis(MyNotes.Repo)
        for _click <- 1..2, do: send(window, {:click, {:choose, :start_empty}, %{modifiers: []}})
        Process.sleep(5000)

        # Nothing but that window is open.
        main = fn ->
          [%{name: :main, module: MyNotes.Window, status: :ok, pid: pid}] =
            Hob.Windows.list(MyNotes.Windows)

          pid
        end

        # A window that crashes comes back, and not with the problem that is solved. So it does
        # if hob's own process for the windows crashes.
        for crash <- [main, fn -> Process.whereis(MyNotes.Windows) end] do
          before = main.()
          Process.exit(crash.(), :kill)
          Process.sleep(2000)
          false = before == main.()
        end

        IO.inspect({problem.kind, MyNotes.Note.all()})
        """,
        env
      )

    assert output =~ "{:damaged, []}"
  end

  @tag :generated
  test "mix hob.release says what the author still has to do", %{folder: folder} do
    {output, 1} = mix(folder, ["hob.release", "--check"], @no_screen)

    assert output =~ "The id com.example.my-notes is a placeholder"
    assert output =~ "names no publisher"
    assert output =~ "mix hob.icon --platforms"
    assert output |> String.split("\n  * ") |> length() == 4, output
  end

  @tag :generated
  test "apps with awkward names pass their own checks", %{tmp: tmp, folder: folder} do
    # The packages are the same, so they are fetched and compiled once.
    shared = [
      {"MIX_DEPS_PATH", Path.join(folder, "deps")},
      {"MIX_BUILD_PATH", Path.join(tmp, "awkward_build")}
    ]

    for app <- ["note", "sandbox", "identity", "hob_notes", String.duplicate("long_app", 8)] do
      other = write!(app, tmp, System.get_env("HOB_CHECKOUT"))
      File.cp!(Path.join(folder, "mix.lock"), Path.join(other, "mix.lock"))
      assert mix!(other, ["ci"], shared ++ @no_screen) =~ "1 property, 8 tests"
    end
  end

  # Needs xvfb-run, dbus-run-session, xdotool, xprop, a software Vulkan driver and
  # the tools of `mix hob.release`.
  @tag :display
  test "the packaged app, installed, opens its window and keeps a note",
       %{tmp: tmp, folder: folder} do
    hob_exs = Path.join(folder, "hob.exs")
    windows = Path.join(folder, "lib/my_notes/windows.ex")
    made = for file <- [hob_exs, windows], do: {file, File.read!(file)}

    # The other tests use this project too, and one wants it as it was made.
    on_exit(fn ->
      for {file, content} <- made, do: File.write!(file, content)
      File.rm_rf!(Path.join(folder, "priv/branding/generated"))
    end)

    # What the README tells an author to do first.
    for {file, old, new} <- [
          {hob_exs, "publisher: nil", ~s(publisher: "A <a@example.com>")},
          {windows, "com.example.my-notes", "org.my-domain.my-notes"}
        ] do
      assert File.read!(file) =~ old
      File.write!(file, String.replace(File.read!(file), old, new))
    end

    mix!(folder, ["hob.icon", "--platforms"], @no_screen)
    mix!(folder, ["hob.release"], @no_screen)

    home = Path.join(tmp, "installed")
    runtime = Path.join(tmp, "runtime")
    for path <- [home, runtime], do: File.mkdir_p!(path)
    File.chmod!(runtime, 0o700)

    env = [
      {"HOME", home},
      {"XDG_DATA_HOME", Path.join(home, "data")},
      {"XDG_CACHE_HOME", Path.join(home, "cache")},
      {"XDG_CONFIG_HOME", Path.join(home, "config")},
      {"XDG_STATE_HOME", Path.join(home, "state")},
      {"XDG_RUNTIME_DIR", runtime},
      {"DBUS_SESSION_BUS_ADDRESS", nil},
      {"DISPLAY", nil},
      {"WAYLAND_DISPLAY", nil},
      {"HOB_HOME", nil},
      {"HOB_HEADLESS", nil}
    ]

    [tarball] = Path.wildcard(Path.join(folder, "dist/*.tar.gz"))
    run!("tar", ["-xzf", tarball, "-C", tmp], tmp, [])
    [install] = Path.wildcard(Path.join(tmp, "my_notes-*/install.sh"))
    run!(install, [], tmp, env)

    script = """
    #{home}/.local/bin/my_notes &
    app=$!
    for _ in $(seq 60); do xprop -name "My Notes" WM_CLASS 2>&1 | grep org.my-domain && break; sleep 1; done
    sleep 3
    xdotool type "from the keyboard"
    xdotool key Return
    sleep 2
    kill -TERM $app
    wait $app
    """

    screen = ["-a", "dbus-run-session", "--", "sh", "-c", script]
    assert run!("xvfb-run", screen, tmp, env) =~ ~s("org.my-domain.my-notes")

    database = Path.join(home, "data/my_notes/app.db")

    code = """
    {:ok, db} = Exqlite.Sqlite3.open(#{inspect(database)})
    {:ok, query} = Exqlite.Sqlite3.prepare(db, "SELECT body FROM notes")
    IO.inspect(Exqlite.Sqlite3.fetch_all(db, query))
    """

    assert mix!(folder, ["run", "--no-start", "-e", code]) =~ ~s({:ok, [["from the keyboard"]]})

    run!(Path.join(home, ".local/lib/my_notes/uninstall.sh"), [], tmp, env)
    refute File.exists?(Path.join(home, ".local/bin/my_notes"))
    assert File.regular?(database)
  end

  # The first part of each module's name, as an app would have to be called to make it.
  defp module_names(lib) do
    for "Elixir." <> module <- lib |> Path.join("ebin") |> File.ls!(),
        [first, _rest] = String.split(module, ".", parts: 2),
        uniq: true,
        do: Macro.underscore(first)
  end

  # Both tests that need it can run alone.
  defp make_release!(folder, env) do
    if not File.exists?(program(folder)),
      do: mix!(folder, ["release"], [{"MIX_ENV", "prod"} | env])
  end

  # By another process: this one would fail if the app ends before the answer is here.
  defp close(name) do
    """
    spawn(fn -> Hob.Windows.close(MyNotes.Windows, #{inspect(name)}) end)
    Process.sleep(60_000)
    raise "the app didn't end"
    """
  end

  defp damage!(installed) do
    database = Path.join(installed, "app.db")
    File.mkdir_p!(installed)
    for file <- Path.wildcard(database <> "*"), do: File.rm!(file)
    File.write!(database, String.duplicate("not a database ", 1000))
  end

  defp write!(app, tmp, hob_checkout) do
    folder = Path.join(tmp, app)
    :ok = app |> files(hob_checkout) |> Project.write(folder)
    folder
  end

  defp files(app, hob_checkout) do
    {:ok, name} = Name.parse(app)
    Project.files(name, hob_checkout)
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

  defp mix(folder, args, env), do: run("mix", args, folder, [{"MIX_ENV", nil} | env])

  defp run!(command, args, folder, env) do
    {output, status} = run(command, args, folder, env)
    assert status == 0, "#{command} #{Enum.join(args, " ")} failed:\n#{output}"
    output
  end

  defp run(command, args, folder, env),
    do: System.cmd(command, args, cd: folder, stderr_to_stdout: true, env: env)
end
