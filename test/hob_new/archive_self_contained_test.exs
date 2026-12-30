defmodule HobNew.ArchiveSelfContainedTest do
  use ExUnit.Case, async: true

  # A Mix archive holds only hob_new's own modules. A call into a Hex dependency
  # passes every test run from this checkout, then raises UndefinedFunctionError
  # for everyone who installed the archive.
  test "hob_new calls only itself, Elixir and Erlang" do
    build_lib = Path.expand(Path.join(Mix.Project.build_path(), "lib"))
    own_lib = Path.join(build_lib, "hob_new")

    modules = Application.spec(:hob_new, :modules)
    assert HobNew.Name in modules

    called =
      for module <- modules,
          beam = Path.join([own_lib, "ebin", "#{module}.beam"]),
          {:ok, {_module, [imports: imports]}} =
            :beam_lib.chunks(String.to_charlist(beam), [:imports]),
          {called, _function, _arity} <- imports,
          uniq: true,
          do: called

    outside =
      for module <- called,
          path = module |> :code.which() |> to_string() |> Path.expand(),
          String.starts_with?(path, build_lib),
          not String.starts_with?(path, own_lib),
          do: module

    assert outside == [],
           "these modules would be missing from the installed archive: #{inspect(outside)}"
  end
end
