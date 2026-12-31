defmodule Mix.Tasks.Hob.NewTest do
  # It makes the project in the current folder, and there is one for the whole VM.
  use ExUnit.Case, async: false

  alias Mix.Tasks.Hob.New

  @moduletag :tmp_dir

  setup do
    shell = Mix.shell()
    Mix.shell(Mix.Shell.Process)
    on_exit(fn -> Mix.shell(shell) end)
  end

  test "makes the project in a folder of that name, and says what comes next", %{tmp_dir: tmp} do
    send(self(), {:mix_shell_input, :yes?, false})
    File.cd!(tmp, fn -> New.run(["my_notes"]) end)

    assert File.read!(Path.join(tmp, "my_notes/mix.exs")) =~ "app: :my_notes"
    refute File.exists?(Path.join(tmp, "my_notes/deps"))

    assert_received {:mix_shell, :info, ["Made My Notes in the folder my_notes."]}
    assert_received {:mix_shell, :info, [next]}
    assert next =~ "cd my_notes\n    mix deps.get\n    mix run --no-halt"
  end

  test "says so when the packages can't be fetched, and what to do later", %{tmp_dir: tmp} do
    path = System.fetch_env!("PATH")
    on_exit(fn -> System.put_env("PATH", path) end)
    File.write!(Path.join(tmp, "mix"), "#!/bin/sh\nexit 1\n")
    File.chmod!(Path.join(tmp, "mix"), 0o755)
    System.put_env("PATH", "#{tmp}:#{path}")

    send(self(), {:mix_shell_input, :yes?, true})
    File.cd!(tmp, fn -> New.run(["my_notes"]) end)

    assert_received {:mix_shell, :error, ["\nThe packages couldn't be fetched." <> _]}
    assert_received {:mix_shell, :info, ["\nNext:\n\n    cd my_notes\n    mix deps.get" <> _]}
  end

  test "a name that can't be used makes nothing, and says why", %{tmp_dir: tmp} do
    assert_raise Mix.Error, ~r/"String" can't be an app name; use lowercase/, fn ->
      File.cd!(tmp, fn -> New.run(["String"]) end)
    end

    assert File.ls!(tmp) == []
  end

  test "a folder with something in it is left alone", %{tmp_dir: tmp} do
    File.mkdir_p!(Path.join(tmp, "my_notes"))
    File.write!(Path.join(tmp, "my_notes/mine"), "")

    assert_raise Mix.Error, ~r/the folder my_notes isn't empty/, fn ->
      File.cd!(tmp, fn -> New.run(["my_notes"]) end)
    end

    assert File.ls!(Path.join(tmp, "my_notes")) == ["mine"]
  end

  test "anything but one name gets the usage" do
    for args <- [[], ["my_notes", "other"], ["--help"]] do
      assert_raise Mix.Error, ~r/Usage: mix hob.new NAME/, fn -> New.run(args) end
    end
  end

  test "in this checkout its own task runs, and not that of an installed archive", %{tmp_dir: tmp} do
    ebin = Path.join(tmp, "archives/hob_new-0.0.1/hob_new-0.0.1/ebin")
    File.mkdir_p!(ebin)
    source = Path.join(tmp, "installed.ex")

    File.write!(source, """
    defmodule Mix.Tasks.Hob.New do
      use Mix.Task
      def run(_args), do: IO.puts("the installed one")
    end
    """)

    # Without Hex, mix would ask whether to install it, and wait.
    for hex <- Path.wildcard(Path.join(Mix.path_for(:archives), "hex-*")),
        do: File.ln_s!(hex, Path.join([tmp, "archives", Path.basename(hex)]))

    {_output, 0} = System.cmd("elixirc", ["-o", ebin, source], stderr_to_stdout: true)

    {output, status} =
      System.cmd("mix", ["hob.new"], env: [{"MIX_HOME", tmp}], stderr_to_stdout: true)

    assert output =~ "Usage: mix hob.new NAME"
    assert status == 1
  end
end
