defmodule HobNew.NameTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias HobNew.Name

  doctest Name

  describe "parse/1 accepts" do
    test "a plain name, and gives its module and title" do
      assert Name.parse("my_notes") ==
               {:ok, %Name{app: "my_notes", module: "MyNotes", title: "My Notes"}}
    end

    test "digits and stray underscores" do
      assert Name.parse("notes_2") ==
               {:ok, %Name{app: "notes_2", module: "Notes2", title: "Notes 2"}}

      assert Name.parse("my__notes_") ==
               {:ok, %Name{app: "my__notes_", module: "MyNotes", title: "My Notes"}}
    end

    test "names that only contain a refused one" do
      for name <- ~w(string_theory hobby console com10 testing my_string ending) do
        assert {:ok, %Name{app: ^name}} = Name.parse(name)
      end
    end

    test "64 characters, but not 65" do
      assert {:ok, %Name{}} = Name.parse(String.duplicate("a", 64))

      assert Name.parse(String.duplicate("a", 65)) ==
               {:error, "the name is 65 characters long; use at most 64"}
    end
  end

  describe "parse/1 refuses" do
    test "spellings that aren't an application name, and says what to use" do
      for name <- [
            "",
            "MyNotes",
            "myNotes",
            "my-notes",
            "my notes",
            "my.notes",
            "2notes",
            "_notes",
            "notés",
            "my_notes\n",
            "../notes",
            "notes\0"
          ] do
        assert {:error, reason} = Name.parse(name)
        assert reason =~ "use lowercase letters (a to z), digits and underscores"
      end
    end

    test "bytes that aren't UTF-8" do
      assert {:error, "<<255, 254>> can't be an app name; " <> _rule} = Name.parse(<<255, 254>>)
    end

    test "a huge input, without repeating all of it" do
      assert {:error, reason} = Name.parse(String.duplicate("A", 1_000_000))
      assert byte_size(reason) < 300
    end

    test "reserved words" do
      for word <- ~w(do end fn nil true false when rescue else maybe receive case if let) do
        assert {:error, reason} = Name.parse(word)
        assert reason =~ "is a reserved word in Elixir or Erlang"
      end
    end

    test "every word this Erlang reserves" do
      {:ok, {:erl_scan, [atoms: atoms]}} = :beam_lib.chunks(:code.which(:erl_scan), [:atoms])
      words = for {_index, atom} <- atoms, :erl_scan.f_reserved_word(atom), do: "#{atom}"
      assert "receive" in words

      for word <- words do
        assert {:error, _reason} = Name.parse(word), "#{word} was accepted"
      end
    end

    test "Windows device names" do
      for name <- ~w(con prn aux nul com0 com1 com9 lpt0 lpt1 lpt9) do
        assert {:error, reason} = Name.parse(name)
        assert reason =~ "can't be a file or folder name on Windows"
      end
    end

    test "names that mean something to Mix or Erlang's command line" do
      for name <- ~w(test boot_var config env run) do
        assert {:error, reason} = Name.parse(name)
        assert reason =~ "already means something to Mix or Erlang's command line"
      end
    end

    test "every name `mix new` refuses" do
      for app <- Mix.Tasks.New.reserved_application_names() do
        assert {:error, _reason} = Name.parse("#{app}"), "#{app} was accepted"
      end
    end

    test "applications hob, Elixir, Erlang and a generated app's dependencies already have" do
      for name <-
            ~w(hob hob_dev hob_new elixir mix hex ex_unit kernel stdlib ssl cc_precompiler
                     db_connection decimal ecto ecto_sql ecto_sqlite3 elixir_make exqlite
                     stream_data telemetry credo ex_slop bunt file_system jason phoenix plug safe_rpc
                     hob_native hob_components rustler rustler_precompiled bandit hpax
                     thousand_island) do
        assert {:error, reason} = Name.parse(name)
        assert reason =~ "is already an application"
      end
    end

    test "every application that comes with this Erlang and this Elixir" do
      elixir_lib = :elixir |> :code.lib_dir() |> Path.dirname()

      for lib <- [:code.lib_dir(), elixir_lib], dir <- File.ls!(lib) do
        app = dir |> String.split("-") |> hd()
        assert {:error, _reason} = Name.parse(app), "#{app} was accepted"
      end
    end

    test "modules that already exist" do
      for {name, module} <- [
            {"string", "String"},
            {"task", "Task"},
            {"string_", "String"},
            {"elixir_", "Elixir"},
            {"uri", "Uri"},
            {"ecto_", "Ecto"},
            {"ex_unit_properties", "ExUnitProperties"},
            {"s_q_l", "SQL"},
            {"identity", "Identity"}
          ] do
        assert {:error, reason} = Name.parse(name)
        assert reason =~ "would create the module #{module}, which is already taken"
      end

      assert {:error, reason} = Name.parse("lists")
      assert reason =~ "is already an Erlang module"
    end
  end

  test "parse/1 creates no atoms from its input" do
    app = "atomless#{System.unique_integer([:positive])}"
    assert {:ok, %Name{module: module}} = Name.parse(app)

    for string <- [app, module, "Elixir." <> module] do
      assert_raise ArgumentError, fn -> String.to_existing_atom(string) end
    end
  end

  property "every accepted name is a portable file name, round-trips, and gives one Elixir alias" do
    check all input <- name_like() do
      with {:ok, name} <- Name.parse(input) do
        assert name.app == input
        assert Name.parse(name.app) == {:ok, name}
        assert name.app =~ ~r/\A[a-z][a-z0-9_]{0,63}\z/

        assert {:__aliases__, _meta, [alias_name]} = Code.string_to_quoted!(name.module)
        assert Atom.to_string(alias_name) == name.module

        assert name.title |> String.replace(" ", "") |> String.downcase() ==
                 String.replace(name.app, "_", "")
      end
    end
  end

  property "any binary, valid UTF-8 or not, returns a name or a readable reason" do
    check all input <- one_of([binary(), string(:utf8), string(:ascii), name_like()]) do
      case Name.parse(input) do
        {:ok, name} ->
          assert %Name{app: ^input} = name

        {:error, reason} ->
          assert String.printable?(reason)
          assert reason =~ ~r/; (use|choose) /
      end
    end
  end

  property "names built from the rules are accepted" do
    check all name <- valid_name() do
      assert {:ok, %Name{app: ^name}} = Name.parse(name)
    end
  end

  property "underscores never turn an existing Elixir module into an accepted name" do
    check all module <- member_of(elixir_modules()),
              gaps <- list_of(string([?_], max_length: 2), length: String.length(module)) do
      name = module |> String.downcase() |> String.graphemes() |> Enum.zip_with(gaps, &(&1 <> &2))
      assert {:error, _reason} = name |> Enum.join() |> Name.parse()
    end
  end

  # No refused name ends in "zq", so the generator follows the rules without
  # repeating the module's lists.
  defp valid_name do
    gen all first <- string(?a..?z, length: 1),
            rest <- string([?a..?z, ?0..?9, ?_], max_length: 61) do
      first <> rest <> "zq"
    end
  end

  # Mostly acceptable, with enough near misses that a loosened rule shows up.
  defp name_like do
    near_miss =
      gen all name <- valid_name(),
              extra <- member_of(["\n", "-", " ", ".", "/", "A", "é", "\0"]),
              at <- integer(0..byte_size(name)) do
        {before, rest} = String.split_at(name, at)
        before <> extra <> rest
      end

    # Its own case, because a regex ending in $ instead of \z lets it through.
    trailing_newline = map(valid_name(), &(&1 <> "\n"))

    frequency([{3, valid_name()}, {2, near_miss}, {1, trailing_newline}])
  end

  defp elixir_modules do
    for module <- Application.spec(:elixir, :modules),
        "Elixir." <> name <- [Atom.to_string(module)],
        uniq: true,
        do: name |> String.split(".") |> hd()
  end
end
